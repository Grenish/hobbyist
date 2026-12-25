package com.grenish.hobbyist

import org.json.JSONObject
import java.time.LocalDate

/**
 * What the widgets show, worked out from what the app last saved (`widgetState`
 * in lib/data/device.dart) and the ticks made on widgets and notifications
 * since. The app may not have run today, so nothing here relies on that.
 *
 * TodayState.swift does the same on iOS. Both are tested against
 * test/widget_cases.json.
 */
class TodayState private constructor(
    val day: LocalDate,
    val onboarded: Boolean,
    val habits: List<Row>,
    val streak: Int,
) {
    class Row(val id: String, val name: String, val icon: String, val done: Boolean)

    val done = habits.count { it.done }
    val total = habits.size
    val perfect = total > 0 && done == total

    companion object {
        fun read(state: String?, ticks: String?, day: LocalDate): TodayState {
            val json = parse(state)
            val saved = LocalDate.parse(json.optString("today", day.toString()))
            val savedMarks = json.optJSONObject("marks") ?: JSONObject()
            val newer = parse(ticks)
            val habits = json.optJSONArray("habits").let { a ->
                List(a?.length() ?: 0) { a!!.getJSONObject(it) }
            }

            fun active(on: LocalDate) = habits.filter {
                val key = on.toString()
                (!it.has("from") || key >= it.getString("from")) &&
                    (!it.has("until") || key < it.getString("until"))
            }

            fun done(id: String, on: LocalDate): Boolean {
                val ticked = newer.optJSONObject(on.toString())
                if (ticked != null && ticked.has(id)) return ticked.optBoolean(id)
                return on == saved && savedMarks.optBoolean(id)
            }

            fun perfect(on: LocalDate) =
                active(on).let { h -> h.isNotEmpty() && h.all { done(it.getString("id"), on) } }

            // Back from today, or from yesterday while today is still open, to
            // the day the app last saved. It counted the days before that one.
            var streak = 0
            var on = if (perfect(day)) day else day.minusDays(1)
            while (on >= saved && perfect(on)) {
                streak++
                on = on.minusDays(1)
            }
            if (on < saved) streak += json.optInt("streak")

            return TodayState(
                day,
                json.optBoolean("onboarded"),
                active(day).map {
                    val id = it.getString("id")
                    Row(id, it.getString("name"), it.getString("icon"), done(id, day))
                },
                streak,
            )
        }

        /** [ticks] with [habit] on [day] set to done, or back to blank. */
        fun tick(ticks: String?, day: LocalDate, habit: String, done: Boolean): String {
            val json = parse(ticks)
            val key = day.toString()
            val marks = json.optJSONObject(key) ?: JSONObject().also { json.put(key, it) }
            marks.put(habit, if (done) true else JSONObject.NULL)
            return json.toString()
        }

        private fun parse(json: String?) =
            runCatching { JSONObject(json ?: "{}") }.getOrElse { JSONObject() }
    }
}
