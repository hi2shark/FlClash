package com.hi2shark.hi2nw.core.mobile

import android.util.Log
import com.hi2shark.hi2nw.core.FrameReceiver
import com.hi2shark.hi2nw.core.PlatformHost

object Mobile {
    init {
        val start = System.nanoTime()
        try {
            System.loadLibrary("core_jni")
        } finally {
            Log.d("FlClash", "Core startup Core.load ${(System.nanoTime() - start) / 1000} us")
        }
    }

    fun touch() {}

    @JvmStatic
    external fun openSession(receiver: FrameReceiver): Long

    @JvmStatic
    external fun sendFrame(
        session: Long,
        frame: ByteArray,
    ): Boolean

    @JvmStatic
    external fun closeSession(session: Long)

    @JvmStatic
    external fun setPlatformHost(host: PlatformHost?)

    @JvmStatic
    external fun adoptFd(fd: Int): Long
}
