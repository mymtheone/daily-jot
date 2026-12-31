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
    // 与 Dart 侧 PhoneCalendarService 约定的 MethodChannel 名称
    private val channelName = "daily_jot/phone_calendar"
    // 日历读取权限请求码
    private val reqCalendar = 20261228
    // 权限申请期间暂存的回调与查询时间范围，授权后继续查询
    private var pendingResult: MethodChannel.Result? = null
    private var pendingStart = 0L
    private var pendingEnd = 0L

    // 只筛选农历、节气与常见节日标题，避免把普通日程读入农历表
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

    // 注册「readLunarEvents」方法：已授权直接查询，未授权先申请 READ_CALENDAR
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

    // 权限申请结果回调：授予权限后继续上次挂起的日历查询，否则返回 DENIED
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

    // 判断事件标题是否包含农历/节气/节日关键词
    private fun isRelevant(title: String): Boolean {
        return keywords.any { title.contains(it) }
    }

    // 只读查询系统日历中指定时间范围内的相关事件；全天事件按 UTC 日期，普通事件按本地时区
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
