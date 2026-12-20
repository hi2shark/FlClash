package com.hi2shark.hi2nw.common

import android.net.ConnectivityManager

object GlobalState {
    val application = ConnectivityManager()
    fun log(text: String): Unit = error(text)
}
