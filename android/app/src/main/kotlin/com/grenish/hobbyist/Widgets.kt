package com.grenish.hobbyist

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import androidx.core.widget.RemoteViewsCompat
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import java.time.LocalDate
import java.time.ZoneId

// Shared with lib/phone.dart.
private const val STATE = "state"
private const val TICKS = "ticks"

private const val HABIT = "habit"
private const val DAY = "day"

private val providers = listOf(TodayWidget::class.java, SproutWidget::class.java)

private fun read(context: Context): TodayState {
    val prefs = HomeWidgetPlugin.getData(context)
    return TodayState.read(
        prefs.getString(STATE, null),
        prefs.getString(TICKS, null),
        LocalDate.now(),
    )
}

private fun redraw(context: Context) {
    val manager = AppWidgetManager.getInstance(context)
    for (provider in providers) {
        val ids = manager.getAppWidgetIds(ComponentName(context, provider))
        if (ids.isEmpty()) continue
        context.sendBroadcast(
            Intent(context, provider)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
        )
    }
}

private fun openApp(context: Context) = HomeWidgetLaunchIntent.getActivity(
    context,
    MainActivity::class.java,
    Uri.parse("hobbyist://today"),
)

private fun subtitle(context: Context, state: TodayState): String {
    val count = context.getString(R.string.widget_count, state.done, state.total)
    return when {
        state.streak < 2 -> count
        else -> context.getString(R.string.widget_count_streak, count, state.streak)
    }
}

/** Redraws when a new day starts, and after anything that moves the clock. */
abstract class DayWidget : AppWidgetProvider() {
    abstract fun draw(context: Context, id: Int, options: Bundle, state: TodayState): RemoteViews

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val state = read(context)
        for (id in ids) {
            manager.updateAppWidget(id, draw(context, id, manager.getAppWidgetOptions(id), state))
        }
        val midnight = state.day.plusDays(1).atStartOfDay(ZoneId.systemDefault())
        // Doesn't wake the phone: nobody is looking until they do.
        context.getSystemService(AlarmManager::class.java).set(
            AlarmManager.RTC,
            midnight.plusSeconds(2).toInstant().toEpochMilli(),
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, WidgetReceiver::class.java).setAction(WidgetReceiver.NEW_DAY),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = onUpdate(context, manager, intArrayOf(id))
}

/** Today's habits, each ticked with a tap. */
class TodayWidget : DayWidget() {
    override fun draw(
        context: Context,
        id: Int,
        options: Bundle,
        state: TodayState,
    ): RemoteViews {
        // Sprout only looks over the card where that still leaves room for the list.
        val short = build(context, id, R.layout.widget_today_short, state)
        val tall = build(context, id, R.layout.widget_today, state)
        if (Build.VERSION.SDK_INT >= 31) {
            return RemoteViews(mapOf(SizeF(100f, 40f) to short, SizeF(100f, TALL.toFloat()) to tall))
        }
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        return if (height in 1 until TALL) short else tall
    }

    private fun build(context: Context, id: Int, layout: Int, state: TodayState) =
        RemoteViews(context.packageName, layout).apply {
            setOnClickPendingIntent(android.R.id.background, openApp(context))
            val started = state.onboarded && state.total > 0
            setViewVisibility(R.id.list, if (started) View.VISIBLE else View.GONE)
            setTextViewText(
                R.id.title,
                context.getString(
                    when {
                        !started -> R.string.widget_start
                        state.perfect -> R.string.widget_perfect
                        else -> R.string.widget_today
                    },
                ),
            )
            setTextViewText(
                R.id.subtitle,
                if (started) {
                    subtitle(context, state)
                } else {
                    context.getString(R.string.widget_start_more)
                },
            )
            if (!started) return@apply

            val rows = RemoteViewsCompat.RemoteCollectionItems.Builder()
                .setHasStableIds(true)
                .setViewTypeCount(2)
            state.habits.forEachIndexed { i, habit -> rows.addItem(i.toLong(), row(context, state, habit)) }
            RemoteViewsCompat.setRemoteAdapter(context, this, id, R.id.list, rows.build())
            setPendingIntentTemplate(
                R.id.list,
                PendingIntent.getBroadcast(
                    context,
                    0,
                    Intent(context, WidgetReceiver::class.java).setAction(WidgetReceiver.TICK),
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0,
                ),
            )
        }

    private fun row(context: Context, state: TodayState, habit: TodayState.Row) =
        RemoteViews(
            context.packageName,
            // Two layouts, so the colours follow light and dark on their own.
            if (habit.done) R.layout.widget_row_done else R.layout.widget_row,
        ).apply {
            setTextViewText(R.id.name, habit.name)
            setImageViewResource(R.id.icon, iconOf(habit.icon))
            setContentDescription(
                R.id.row,
                context.getString(
                    if (habit.done) R.string.widget_done else R.string.widget_not_done,
                    habit.name,
                ),
            )
            setOnClickFillInIntent(
                R.id.row,
                Intent().putExtra(HABIT, habit.id).putExtra(DAY, state.day.toString()),
            )
        }

    private companion object {
        const val TALL = 220
    }
}

/** Sprout, happier the more is done. */
class SproutWidget : DayWidget() {
    override fun draw(
        context: Context,
        id: Int,
        options: Bundle,
        state: TodayState,
    ) = RemoteViews(
        context.packageName,
        if (state.perfect) R.layout.widget_sprout_perfect else R.layout.widget_sprout,
    ).apply {
        setOnClickPendingIntent(android.R.id.background, openApp(context))
        val started = state.onboarded && state.total > 0
        setImageViewResource(
            R.id.sprout,
            when {
                state.perfect -> R.drawable.sprout_cool
                state.done > 0 || !started -> R.drawable.sprout_wave
                else -> R.drawable.sprout_read
            },
        )
        setTextViewText(
            R.id.title,
            if (started) "${state.done}/${state.total}" else context.getString(R.string.widget_hello),
        )
        setTextViewText(
            R.id.subtitle,
            when {
                !started -> context.getString(R.string.widget_start)
                state.streak >= 2 -> context.getString(R.string.widget_streak, state.streak)
                state.perfect -> context.getString(R.string.widget_perfect)
                state.done == 0 -> context.getString(R.string.widget_none)
                else -> context.getString(R.string.widget_to_go, state.total - state.done)
            },
        )
    }
}

/** Ticks from the list, a new day, and changes to the clock. */
class WidgetReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == TICK) tick(context, intent)
        redraw(context)
    }

    private fun tick(context: Context, intent: Intent) {
        val state = read(context)
        // Left over from yesterday's list: only draw today's.
        if (intent.getStringExtra(DAY) != state.day.toString()) return
        val habit = state.habits.find { it.id == intent.getStringExtra(HABIT) } ?: return
        val prefs = HomeWidgetPlugin.getData(context)
        val ticks = TodayState.tick(prefs.getString(TICKS, null), state.day, habit.id, !habit.done)
        prefs.edit().putString(TICKS, ticks).commit()
        // Runs widgetTicked in lib/phone.dart, for the save file and reminders.
        HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("hobbyist://ticked")).send()
    }

    companion object {
        const val TICK = "com.grenish.hobbyist.TICK"
        const val NEW_DAY = "com.grenish.hobbyist.NEW_DAY"
    }
}

private fun iconOf(name: String) = when (name) {
    "exercise" -> R.drawable.habit_exercise
    "walk" -> R.drawable.habit_walk
    "heart" -> R.drawable.habit_heart
    "sleep" -> R.drawable.habit_sleep
    "water" -> R.drawable.habit_water
    "food" -> R.drawable.habit_food
    "book" -> R.drawable.habit_book
    "skill" -> R.drawable.habit_skill
    "write" -> R.drawable.habit_write
    "code" -> R.drawable.habit_code
    "music" -> R.drawable.habit_music
    "art" -> R.drawable.habit_art
    "money" -> R.drawable.habit_money
    "business" -> R.drawable.habit_business
    "people" -> R.drawable.habit_people
    else -> R.drawable.habit_star
}
