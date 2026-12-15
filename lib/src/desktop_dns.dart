import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

class DesktopDns {
  static const _key = 'desktop_dns_backup_v1';

  static Future<String> apply(String address) async {
    if (Platform.isWindows) return _windows(address);
    if (Platform.isLinux) return _linux(address);
    if (Platform.isMacOS) return _mac(address);
    throw UnsupportedError('Unsupported desktop platform.');
  }

  static Future<String> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) throw StateError('No previous DNS settings are saved.');
    final b = jsonDecode(raw) as Map<String, dynamic>;
    switch (b['platform']) {
      case 'windows':
        final alias = b['interface'] as String;
        final family = b['family'] as String;
        final servers = (b['servers'] as List).cast<String>();
        final action = servers.isEmpty
          ? 'Set-DnsClientServerAddress -InterfaceAlias ${_ps(alias)} -AddressFamily $family -ResetServerAddresses'
          : 'Set-DnsClientServerAddress -InterfaceAlias ${_ps(alias)} -AddressFamily $family -ServerAddresses @(${servers.map(_ps).join(',')})';
        await _windowsElevated(action);
        break;
      case 'linux':
        final name = b['connection'] as String;
        final family = b['family'] as String;
        await _run('pkexec', ['nmcli','connection','modify',name,'$family.dns',b['dns'] as String,'$family.ignore-auto-dns',b['ignore'] as String]);
        await _run('pkexec', ['nmcli','connection','up',name]);
        break;
      case 'macos':
        final name = b['service'] as String;
        final servers = (b['servers'] as List).cast<String>();
        await _macElevated('networksetup -setdnsservers ${_sh(name)} ${servers.isEmpty ? 'empty' : servers.map(_sh).join(' ')}');
        break;
      default:
        throw StateError('Unknown saved DNS configuration.');
    }
    await prefs.remove(_key);
    return 'Previous DNS settings restored.';
  }

  static Future<String> _windows(String address) async {
    final family = address.contains(':') ? 'IPv6' : 'IPv4';
    final result = await _run('powershell', ['-NoProfile','-Command',
      "\$c=Get-NetIPConfiguration | Where-Object { \$_.IPv4DefaultGateway -ne \$null -or \$_.IPv6DefaultGateway -ne \$null } | Select-Object -First 1; if(-not \$c){throw 'No active adapter'}; \$root=if('$family' -eq 'IPv4'){'HKLM:\\SYSTEM\\CurrentControlSet\\Services\\Tcpip\\Parameters\\Interfaces'}else{'HKLM:\\SYSTEM\\CurrentControlSet\\Services\\Tcpip6\\Parameters\\Interfaces'}; \$guid=\$c.InterfaceGuid.ToString('B'); \$key=Join-Path \$root \$guid; \$static=(Get-ItemProperty -Path \$key -Name NameServer -ErrorAction SilentlyContinue).NameServer; \$s=if(\$static){@(\$static -split ',')}else{@()}; [pscustomobject]@{interface=\$c.InterfaceAlias;servers=@(\$s)} | ConvertTo-Json -Compress"]);
    final data = jsonDecode(result.stdout.toString()) as Map<String,dynamic>;
    final alias = data['interface'] as String;
    final servers = (data['servers'] as List).cast<String>();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key,jsonEncode({'platform':'windows','interface':alias,'family':family,'servers':servers}));
    await _windowsElevated('Set-DnsClientServerAddress -InterfaceAlias ${_ps(alias)} -AddressFamily $family -ServerAddresses @(${_ps(address)})');
    return 'DNS applied to $alias.';
  }

  static Future<String> _linux(String address) async {
    final active = await _run('nmcli',['-t','-f','NAME,DEVICE','connection','show','--active']);
    final row = active.stdout.toString().split('\n').firstWhere((s)=>s.trim().isNotEmpty && !s.startsWith('lo:'),orElse:()=> '');
    if(row.isEmpty) throw StateError('No active NetworkManager connection was found.');
    final name = row.split(':').first.replaceAll(r'\:',':');
    final family = address.contains(':') ? 'ipv6' : 'ipv4';
    final old = await _run('nmcli',['-g','$family.dns,$family.ignore-auto-dns','connection','show',name]);
    final values = old.stdout.toString().trim().split('\n');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key,jsonEncode({'platform':'linux','connection':name,'family':family,'dns':values.isNotEmpty?values[0]:'','ignore':values.length>1&&values[1].isNotEmpty?values[1]:'no'}));
    await _run('pkexec',['nmcli','connection','modify',name,'$family.dns',address,'$family.ignore-auto-dns','yes']);
    await _run('pkexec',['nmcli','connection','up',name]);
    return 'DNS applied to $name.';
  }

  static Future<String> _mac(String address) async {
    final route = await _run('route',['-n','get','default']);
    final device = RegExp(r'interface:\s*(\S+)').firstMatch(route.stdout.toString())?.group(1);
    if(device==null) throw StateError('Could not detect the active network interface.');
    final order = await _run('networksetup',['-listnetworkserviceorder']);
    String? service;
    for(final block in order.stdout.toString().split(RegExp(r'(?=\(\d+\)\s)'))) {
      if(RegExp('Device: ${RegExp.escape(device)}(?:,|\\))').hasMatch(block)) {
        service=RegExp(r'^\(\d+\)\s*(.+)').firstMatch(block)?.group(1)?.trim();
      }
    }
    if(service==null || service.startsWith('*')) throw StateError('Could not find the active macOS network service.');
    final old=await _run('networksetup',['-getdnsservers',service]);
    final text=old.stdout.toString().trim();
    final servers=text.startsWith("There aren't any DNS Servers")?<String>[]:text.split('\n').where((s)=>s.trim().isNotEmpty).toList();
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString(_key,jsonEncode({'platform':'macos','service':service,'servers':servers}));
    await _macElevated('networksetup -setdnsservers ${_sh(service)} ${_sh(address)}');
    return 'DNS applied to $service.';
  }

  static Future<void> _windowsElevated(String command) async {
    final bytes=<int>[];
    for(final c in command.codeUnits){bytes..add(c&255)..add((c>>8)&255);}
    final encoded=base64Encode(bytes);
    await _run('powershell',['-NoProfile','-Command',"\$p=Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList @('-NoProfile','-EncodedCommand','$encoded'); exit \$p.ExitCode"]);
  }
  static Future<void> _macElevated(String command) async {
    final escaped=command.replaceAll('\\','\\\\').replaceAll('"','\\"');
    await _run('osascript',['-e','do shell script "$escaped" with administrator privileges']);
  }
  static String _ps(String s)=>"'${s.replaceAll("'","''")}'";
  static String _sh(String s)=>"'${s.replaceAll("'","'\\''")}'";
  static Future<ProcessResult> _run(String exe,List<String> args) async {
    final r=await Process.run(exe,args);
    if(r.exitCode!=0){
      final detail=r.stderr.toString().trim().isNotEmpty?r.stderr.toString().trim():r.stdout.toString().trim();
      throw StateError(detail.isEmpty?'$exe failed (${r.exitCode}).':detail);
    }
    return r;
  }
}
