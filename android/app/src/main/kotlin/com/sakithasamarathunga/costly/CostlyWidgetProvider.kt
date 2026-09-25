package com.sakithasamarathunga.costly

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home-screen widget: this month's spend and the balance, plus a + that opens
 * the Add expense sheet. Figures are written by HomeWidgetSync on the Dart
 * side; `state` is "ok", "locked" (app lock on) or "signed_out", and only
 * "ok" ever carries figures.
 */
class CostlyWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val state = widgetData.getString("state", "signed_out")
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.costly_widget)
            val ok = state == "ok"
            val figures = if (ok) View.VISIBLE else View.GONE
            views.setViewVisibility(R.id.widget_month, figures)
            views.setViewVisibility(R.id.widget_spent, figures)
            views.setViewVisibility(R.id.widget_balance, figures)
            views.setViewVisibility(R.id.widget_status, if (ok) View.GONE else View.VISIBLE)
            if (ok) {
                views.setTextViewText(R.id.widget_month, widgetData.getString("month", ""))
                views.setTextViewText(R.id.widget_spent, widgetData.getString("spent", ""))
                views.setTextViewText(
                    R.id.widget_balance,
                    "Balance " + widgetData.getString("balance", ""),
                )
            } else {
                views.setTextViewText(
                    R.id.widget_status,
                    if (state == "locked") "Costly is locked" else "Open Costly to sign in",
                )
            }
            views.setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
            )
            views.setOnClickPendingIntent(
                R.id.widget_add,
                HomeWidgetLaunchIntent.getActivity(
                    context, MainActivity::class.java, Uri.parse("costly://add"),
                ),
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
