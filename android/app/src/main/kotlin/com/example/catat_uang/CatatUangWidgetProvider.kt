package com.example.catat_uang

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class CatatUangWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.catatuang_home_widget).apply {
                val balance = widgetData.getString("total_balance", "Rp0") ?: "Rp0"
                val sources = widgetData.getString(
                    "active_sources_text",
                    "Buka aplikasi untuk memuat saldo"
                ) ?: "Buka aplikasi untuk memuat saldo"
                val streak = widgetData.getString("streak_count_text", "0 Hari") ?: "0 Hari"
                val streakStatus = widgetData.getString(
                    "streak_status_text",
                    "Catat 1 transaksi hari ini"
                ) ?: "Catat 1 transaksi hari ini"
                val updatedAt = widgetData.getString("updated_at_text", "Cantuang") ?: "Cantuang"
                val income = widgetData.getString("income_text", "+Rp0") ?: "+Rp0"
                val expense = widgetData.getString("expense_text", "-Rp0") ?: "-Rp0"

                setTextViewText(R.id.tv_widget_balance, balance)
                setTextViewText(R.id.tv_widget_sources, sources)
                setTextViewText(R.id.tv_widget_streak, streak)
                setTextViewText(R.id.tv_widget_streak_status, streakStatus)
                setTextViewText(R.id.tv_widget_updated, updatedAt)
                setTextViewText(R.id.tv_widget_income, income)
                setTextViewText(R.id.tv_widget_expense, expense)

                val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java
                )
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                setOnClickPendingIntent(R.id.btn_widget_add, pendingIntent)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
