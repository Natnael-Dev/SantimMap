package app.santimmap

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews
import java.text.DecimalFormat

class BalanceWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) = draw(c, m, ids)

    companion object {
        fun refresh(c: Context) {
            val m = AppWidgetManager.getInstance(c) ?: return
            val ids = m.getAppWidgetIds(ComponentName(c, BalanceWidget::class.java))
            if (ids.isNotEmpty()) draw(c, m, ids)
        }

        private fun birr(s: String?) = s?.toLongOrNull()?.let { DecimalFormat("#,##0").format(it / 100) }

        private fun draw(c: Context, m: AppWidgetManager, ids: IntArray) {
            val p = c.getSharedPreferences("widget", 0)
            val v = RemoteViews(c.packageName, R.layout.balance_widget)
            v.setTextViewText(R.id.balance, birr(p.getString("a", null)) ?: "••••")
            v.setTextViewText(R.id.daily, birr(p.getString("b", null)).takeIf { p.getString("a", "") != "" }
                ?.let { c.getString(R.string.widget_daily, it) } ?: "")
            v.setOnClickPendingIntent(R.id.root, Shared.open(c))
            m.updateAppWidget(ids, v)
        }
    }
}
