package com.grenish.hobbyist

import java.io.File
import java.time.LocalDate
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test

class TodayStateTest {
    /** The expected values come from the app itself: see test/device_test.dart. */
    @Test
    fun `widgets agree with the app`() {
        val cases = JSONArray(File("../../test/widget_cases.json").readText())
        for (i in 0 until cases.length()) {
            val case = cases.getJSONObject(i)
            val name = case.getString("name")
            val state = TodayState.read(
                case.getJSONObject("state").toString(),
                case.getJSONObject("ticks").toString(),
                LocalDate.parse(case.getString("day")),
            )
            val expect = case.getJSONObject("expect")
            assertEquals(name, expect.getBoolean("onboarded"), state.onboarded)
            assertEquals(name, expect.getInt("streak"), state.streak)
            val habits = expect.getJSONArray("habits")
            assertEquals(
                name,
                List(habits.length()) { habits.getJSONObject(it) }
                    .map { it.getString("id") to it.getBoolean("done") },
                state.habits.map { it.id to it.done },
            )
        }
        assertEquals(12, cases.length())
    }

    @Test
    fun `ticks add up`() {
        val day = LocalDate.of(2026, 12, 25)
        val one = TodayState.tick(null, day, "exercise", true)
        val two = TodayState.tick(one, day, "money", true)
        val back = JSONObject(TodayState.tick(two, day, "exercise", false))
        val marks = back.getJSONObject("2026-12-25")
        assertEquals(true, marks.isNull("exercise") && marks.has("exercise"))
        assertEquals(true, marks.getBoolean("money"))
    }

    @Test
    fun `nothing saved yet, or something broken, is an empty start`() {
        for (json in listOf(null, "", "nonsense")) {
            val state = TodayState.read(json, json, LocalDate.of(2026, 12, 25))
            assertEquals(false, state.onboarded)
            assertEquals(0, state.total)
        }
    }
}
