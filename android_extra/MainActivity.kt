package com.example.daily_jot

import android.Manifest
import android.content.pm.PackageManager
import android.database.Cursor
import android.provider.CalendarContract
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/// 只读手机系统日历中的「中国农历 / 二十四节气 / 传统节日」事件。
/// CI 生成完整 Android 工程后会把本文件复制到 MainActivity.kt。
class MainActivity : FlutterActivity() {
    private val channelName = "daily_jot/phone_calendar"
    private val reqCalendar = 20261228
    private var pendingResult: MethodChannel.Result? = null
    private var pendingStart = 0L
    private var pendingEnd = 0L

    private val keywords = listOf(
        "农历", "初一", "廿", "除夕", "春节", "元宵", "龙抬头", "端午", "七夕", "中元",
        "中秋", "重阳", "腊八", "小年", "元旦", "情人节", "妇女节", "植树节", "愚人节",
        "劳动节", "青年节", "儿童节", "建党节", "建军节", "教师节", "烈士纪念日",
        "国庆节", "平安夜", "圣诞节",
        "小寒", "大寒", "立春", "雨水", "惊蛰", "春分", "清明", "谷雨",
        "立夏", "小满", "芒种", "夏至", "小暑", "大暑", "立秋", "处暑",
        "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至",
        "节气"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "readLunarEvents") {
                    val start = call.argument<Long>("start") ?: 0L
                    val end = call.argument<Long>("end") ?: 0L
                    if (ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.READ_CALENDAR
                        ) == PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(queryEvents(start, end))
                    } else {
                        pendingResult = result
                        pendingStart = start
                        pendingEnd = end
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.READ_CALENDAR),
                            reqCalendar
                        )
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != reqCalendar) return
        val result = pendingResult ?: return
        pendingResult = null
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            result.success(queryEvents(pendingStart, pendingEnd))
        } else {
            result.error("DENIED", "未授予日历读取权限", null)
        }
    }

    private fun isRelevant(title: String): Boolean {
        return keywords.any { title.contains(it) }
    }

    private fun queryEvents(start: Long, end: Long): List<Map<String, Any>> {
        val out = ArrayList<Map<String, Any>>()
        val projection = arrayOf(
            CalendarContract.Events.DTSTART,
            CalendarContract.Events.TITLE,
            CalendarContract.Events.ALL_DAY
        )
        val selection =
            "${CalendarContract.Events.DTSTART} >= ? AND " +
                "${CalendarContract.Events.DTSTART} <= ? AND " +
                "${CalendarContract.Events.DELETED} = 0"
        val args = arrayOf(start.toString(), end.toString())
        val utcDay = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        val localDay = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
            timeZone = TimeZone.getDefault()
        }
        var cursor: Cursor? = null
        try {
            cursor = contentResolver.query(
                CalendarContract.Events.CONTENT_URI,
                projection,
                selection,
                args,
                "${CalendarContract.Events.DTSTART} ASC"
            )
            while (cursor != null && cursor.moveToNext()) {
                val ts = cursor.getLong(0)
                val title = cursor.getString(1) ?: continue
                if (!isRelevant(title)) continue
                val allDay = cursor.getInt(2) == 1
                val date = (if (allDay) utcDay else localDay).format(Date(ts))
                out.add(mapOf("date" to date, "title" to title))
            }
        } catch (_: Exception) {
        } finally {
            cursor?.close()
        }
        return out
    }
}
