package app.santimmap

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews
import java.text.DecimalFormat
import java.time.LocalDate

/** What came in and went out today. It never shows how much money there is. */
class BalanceWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) = draw(c, m, ids)

    companion object {
        fun refresh(c: Context) {
            val m = AppWidgetManager.getInstance(c) ?: return
            val ids = m.getAppWidgetIds(ComponentName(c, BalanceWidget::class.java))
            if (ids.isNotEmpty()) draw(c, m, ids)
        }

        private fun line(c: Context, santim: String?, today: Boolean, some: Int, none: Int): String {
            val v = santim?.toLongOrNull() ?: return c.getString(some, "••••")
            // Yesterday's figures must not stand under "Today".
            if (v == 0L || !today) return c.getString(none)
            return c.getString(some, DecimalFormat("#,##0.##").format(v.toBigDecimal().movePointLeft(2)))
        }

        private fun draw(c: Context, m: AppWidgetManager, ids: IntArray) {
            val p = c.getSharedPreferences("widget", 0)
            val v = RemoteViews(c.packageName, R.layout.balance_widget)
            val today = p.getLong("day", 0) == LocalDate.now().toEpochDay()
            v.setTextViewText(R.id.came_in, line(c, p.getString("in", null), today, R.string.widget_in, R.string.widget_none_in))
            v.setTextViewText(R.id.went_out, line(c, p.getString("out", null), today, R.string.widget_out, R.string.widget_none_out))
            v.setOnClickPendingIntent(R.id.root, Shared.open(c))
            m.updateAppWidget(ids, v)
        }
    }
}
