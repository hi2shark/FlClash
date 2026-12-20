package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.service.models.VpnOptions
import java.util.concurrent.atomic.AtomicReference

interface RunResources {
    fun startModules()

    fun stopModules()

    /** Null for a service that has none. */
    fun openTunnel(options: VpnOptions): Tunnel?
}

interface Tunnel {
    fun attach()

    fun discard()

    fun detach()
}

/** [end] invalidates the run at once, never waiting for a start in flight, and releases only what it took. */
class ManagedRuns(private val resources: RunResources) {
    private class Run(val id: RunId) {
        var modules = false
        var tunnel: Tunnel? = null
    }

    private val lock = Any()
    private val current = AtomicReference<Run?>()
    private var opened: Run? = null

    fun start(id: RunId, options: VpnOptions, admitted: () -> Boolean) {
        val run = Run(id)
        try {
            synchronized(lock) {
                opened?.let(::release)
                opened = run
                current.set(run)
                resources.startModules()
                run.modules = true
            }
            val tunnel = resources.openTunnel(options) ?: return
            synchronized(lock) {
                // Taken before the Core has it: a Core that fails to take the descriptor still
                // leaves the system routing into it, so the failure has to release it too.
                if (current.get() !== run || !admitted()) {
                    tunnel.discard()
                    error("The run ended before its tunnel was handed over")
                }
                run.tunnel = tunnel
                tunnel.attach()
            }
        } catch (error: Exception) {
            current.compareAndSet(run, null)
            synchronized(lock) { release(run) }
            throw error
        }
    }

    fun holds(id: RunId): Boolean = current.get()?.id == id

    fun currentRun(): RunId? = current.get()?.id

    fun suspend(): Boolean = synchronized(lock) {
        val run = current.get() ?: return@synchronized false
        run.tunnel?.let { tunnel ->
            run.tunnel = null
            tunnel.detach()
        }
        true
    }

    fun resume(options: VpnOptions, admitted: () -> Boolean): Boolean {
        val run = current.get() ?: return false
        return try {
            synchronized(lock) {
                check(current.get() === run && admitted()) { "The run ended before resume" }
                check(run.tunnel == null) { "The run already has a tunnel" }
                val tunnel = resources.openTunnel(options) ?: return@synchronized true
                if (current.get() !== run || !admitted()) {
                    tunnel.discard()
                    return@synchronized false
                }
                run.tunnel = tunnel
                try {
                    tunnel.attach()
                } catch (error: Exception) {
                    run.tunnel = null
                    tunnel.detach()
                    throw error
                }
                true
            }
        } catch (error: Exception) {
            synchronized(lock) {
                run.tunnel?.let { tunnel ->
                    run.tunnel = null
                    tunnel.discard()
                }
            }
            throw error
        }
    }

    fun end(): RunId? {
        val run = current.getAndSet(null) ?: return null
        synchronized(lock) { release(run) }
        return run.id
    }

    private fun release(run: Run) {
        if (opened === run) {
            opened = null
        }
        try {
            if (run.modules) {
                run.modules = false
                resources.stopModules()
            }
        } finally {
            run.tunnel?.let { tunnel ->
                run.tunnel = null
                tunnel.detach()
            }
        }
    }
}
