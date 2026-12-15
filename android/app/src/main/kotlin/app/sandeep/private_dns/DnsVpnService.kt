package app.sandeep.private_dns

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import kotlin.concurrent.thread

class DnsVpnService : VpnService() {
    companion object {
        const val ACTION_START = "app.sandeep.private_dns.START"
        const val ACTION_STOP = "app.sandeep.private_dns.STOP"
        const val EXTRA_UPSTREAM = "upstream"
        private const val CHANNEL = "private_dns_vpn"
    }

    @Volatile private var running = false
    private var tunnel: ParcelFileDescriptor? = null
    private var worker: Thread? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopTunnel()
            stopForeground(true)
            stopSelf()
            return START_NOT_STICKY
        }
        val upstream = intent?.getStringExtra(EXTRA_UPSTREAM) ?: return START_NOT_STICKY
        startForeground(41, notification())
        startTunnel(upstream)
        return START_STICKY
    }

    private fun notification(): Notification {
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Private DNS", NotificationManager.IMPORTANCE_LOW))
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        return builder.setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentTitle("Private DNS is running")
            .setContentText("DNS requests are routed to your selected DNS server.")
            .setOngoing(true).build()
    }

    private fun startTunnel(upstream: String) {
        stopTunnel()
        try {
            tunnel = Builder()
                .setSession("Private DNS Injector")
                .setMtu(1500)
                .addAddress("10.77.0.1", 32)
                .addDnsServer("10.77.0.2")
                .addRoute("10.77.0.2", 32)
                .establish()
            val fd = tunnel ?: run { stopSelf(); return }
            running = true
            worker = thread(name = "private-dns-forwarder") {
                val input = FileInputStream(fd.fileDescriptor)
                val output = FileOutputStream(fd.fileDescriptor)
                val buffer = ByteArray(32767)
                while (running) {
                    try {
                        val length = input.read(buffer)
                        if (length <= 0) continue
                        val request = buffer.copyOf(length)
                        val response = forwardDns(request, upstream) ?: continue
                        output.write(response)
                    } catch (_: Exception) {
                        if (running) continue
                    }
                }
                try { input.close() } catch (_: Exception) {}
                try { output.close() } catch (_: Exception) {}
            }
        } catch (_: Exception) {
            stopTunnel()
            stopSelf()
        }
    }

    private fun forwardDns(packet: ByteArray, upstream: String): ByteArray? {
        if (packet.size < 28 || (packet[0].toInt() and 0xF0) != 0x40) return null
        val ihl = (packet[0].toInt() and 0x0F) * 4
        if (ihl < 20 || packet.size < ihl + 8 || packet[9].toInt() != 17) return null
        val destination = InetAddress.getByAddress(packet.copyOfRange(16, 20)).hostAddress
        if (destination != "10.77.0.2") return null
        val sourcePort = u16(packet, ihl)
        val destinationPort = u16(packet, ihl + 2)
        if (destinationPort != 53) return null
        val udpLength = u16(packet, ihl + 4)
        if (udpLength < 8 || ihl + udpLength > packet.size) return null
        val query = packet.copyOfRange(ihl + 8, ihl + udpLength)
        return try {
            val socket = DatagramSocket()
            try {
                if (!protect(socket)) return null
                socket.soTimeout = 5000
                val target = InetAddress.getByName(upstream)
                socket.send(DatagramPacket(query, query.size, target, 53))
                val answer = ByteArray(4096)
                val received = DatagramPacket(answer, answer.size)
                socket.receive(received)
                buildResponse(packet, ihl, sourcePort, received.data.copyOf(received.length))
            } finally {
                socket.close()
            }
        } catch (_: Exception) { null }
    }

    private fun buildResponse(request: ByteArray, ihl: Int, sourcePort: Int, dns: ByteArray): ByteArray {
        val out = ByteArray(20 + 8 + dns.size)
        out[0] = 0x45
        put16(out, 2, out.size)
        put16(out, 4, u16(request, 4))
        put16(out, 6, 0x4000)
        out[8] = 64
        out[9] = 17
        System.arraycopy(request, 16, out, 12, 4)
        System.arraycopy(request, 12, out, 16, 4)
        put16(out, 10, checksum(out, 0, 20))
        put16(out, 20, 53)
        put16(out, 22, sourcePort)
        put16(out, 24, 8 + dns.size)
        System.arraycopy(dns, 0, out, 28, dns.size)
        return out
    }

    private fun u16(bytes: ByteArray, offset: Int): Int =
        ((bytes[offset].toInt() and 255) shl 8) or (bytes[offset + 1].toInt() and 255)

    private fun put16(bytes: ByteArray, offset: Int, value: Int) {
        bytes[offset] = (value shr 8).toByte()
        bytes[offset + 1] = value.toByte()
    }

    private fun checksum(bytes: ByteArray, offset: Int, length: Int): Int {
        var sum = 0
        var i = offset
        while (i < offset + length) {
            sum += ((bytes[i].toInt() and 255) shl 8) or (bytes[i + 1].toInt() and 255)
            i += 2
        }
        while ((sum shr 16) != 0) sum = (sum and 0xffff) + (sum shr 16)
        return sum.inv() and 0xffff
    }

    private fun stopTunnel() {
        running = false
        try { tunnel?.close() } catch (_: Exception) {}
        tunnel = null
        worker = null
    }

    override fun onDestroy() {
        stopTunnel()
        stopForeground(true)
        super.onDestroy()
    }
}
