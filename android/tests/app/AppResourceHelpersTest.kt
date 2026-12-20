package com.hi2shark.hi2nw

import android.content.ComponentCallbacks2
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.util.concurrent.TimeUnit

class AppResourceHelpersTest {
    @Test
    fun `trim callbacks run for app background and memory pressure levels`() {
        val levels = listOf(
            ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN,
            ComponentCallbacks2.TRIM_MEMORY_BACKGROUND,
            ComponentCallbacks2.TRIM_MEMORY_MODERATE,
            ComponentCallbacks2.TRIM_MEMORY_COMPLETE,
            ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW,
            ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL,
        )
        for (level in levels) {
            assertTrue("level $level", FlClashApplication.shouldTrimTransientCaches(level))
        }
        assertFalse(FlClashApplication.shouldTrimTransientCaches(ComponentCallbacks2.TRIM_MEMORY_RUNNING_MODERATE))
    }

    @Test
    fun `icon sweep removes old package directories and preserves default and recent icons`() {
        val root = File("build/test-icons-${System.nanoTime()}").apply { mkdirs() }
        try {
            val now = System.currentTimeMillis()
            val cutoff = now - TimeUnit.DAYS.toMillis(30)
            val oldPackage = File(root, "old.package").apply { mkdirs() }
            File(oldPackage, "1.webp").writeBytes(byteArrayOf(1))
            assertTrue(oldPackage.setLastModified(cutoff - 1))
            assertTrue(File(oldPackage, "1.webp").setLastModified(cutoff - 1))

            val recentPackage = File(root, "recent.package").apply { mkdirs() }
            val recentIcon = File(recentPackage, "2.webp").apply { writeBytes(byteArrayOf(2)) }
            assertTrue(recentIcon.setLastModified(now))
            assertTrue(recentPackage.setLastModified(cutoff - 1))

            val defaultIcon = File(root, "default_icon.webp").apply { writeBytes(byteArrayOf(3)) }
            assertTrue(defaultIcon.setLastModified(cutoff - 1))

            sweepStaleIcons(root, now)

            assertFalse(oldPackage.exists())
            assertTrue(recentIcon.exists())
            assertTrue(defaultIcon.exists())
        } finally {
            root.deleteRecursively()
        }
    }

    @Test
    fun `icon touch refreshes only files older than seven days`() {
        val root = File("build/test-icon-touch-${System.nanoTime()}").apply { mkdirs() }
        try {
            val now = System.currentTimeMillis()
            val icon = File(root, "icon.webp").apply { writeBytes(byteArrayOf(1)) }
            assertTrue(icon.setLastModified(now - TimeUnit.DAYS.toMillis(8)))
            touchIconIfStale(icon, now)
            assertEquals(now, icon.lastModified())

            assertTrue(icon.setLastModified(now - TimeUnit.DAYS.toMillis(1)))
            touchIconIfStale(icon, now + TimeUnit.DAYS.toMillis(1))
            assertEquals(now - TimeUnit.DAYS.toMillis(1), icon.lastModified())
        } finally {
            root.deleteRecursively()
        }
    }
}
