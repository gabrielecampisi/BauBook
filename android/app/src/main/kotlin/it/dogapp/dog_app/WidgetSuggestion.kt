package it.dogapp.dog_app

internal data class WidgetSuggestion(val message: String, val button: String, val action: String)

internal fun widgetSuggestion(scenario: String, pending: Int?, minute: Int): WidgetSuggestion {
    val current = if (pending != null && minute > pending) "late" else scenario
    return when (current) {
        "welcome" -> WidgetSuggestion("muffinWelcome", "newAnimal", "newAnimal")
        "late" -> WidgetSuggestion("muffinLate", "goTherapy", "therapy")
        "overdue" -> WidgetSuggestion("muffinOverdue", "check", "deadlines")
        "therapy" -> WidgetSuggestion("muffinTherapy", "goTherapy", "therapy")
        "due" -> WidgetSuggestion("muffinDue", "goDeadlines", "deadlines")
        "ok" -> WidgetSuggestion("muffinOk", "assistant", "assistant")
        else -> WidgetSuggestion("refresh", "refresh", "settings")
    }
}
