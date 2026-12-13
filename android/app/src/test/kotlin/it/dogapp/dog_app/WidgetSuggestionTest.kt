package it.dogapp.dog_app

import org.junit.Assert.assertEquals
import org.junit.Test

class WidgetSuggestionTest {
    @Test
    fun suggestionChoosesMatchingMessageButtonAndAction() {
        val cases = mapOf(
            "welcome" to WidgetSuggestion("muffinWelcome", "newAnimal", "newAnimal"),
            "therapy" to WidgetSuggestion("muffinTherapy", "goTherapy", "therapy"),
            "late" to WidgetSuggestion("muffinLate", "goTherapy", "therapy"),
            "overdue" to WidgetSuggestion("muffinOverdue", "check", "deadlines"),
            "due" to WidgetSuggestion("muffinDue", "goDeadlines", "deadlines"),
            "ok" to WidgetSuggestion("muffinOk", "assistant", "assistant"),
            "" to WidgetSuggestion("refresh", "refresh", "settings"),
        )
        for ((scenario, expected) in cases) {
            assertEquals(scenario, expected, widgetSuggestion(scenario, null, 600))
        }
    }

    @Test
    fun pendingTherapyBecomesLateOnlyAfterItsTime() {
        assertEquals("muffinTherapy", widgetSuggestion("therapy", 600, 600).message)
        assertEquals(
            WidgetSuggestion("muffinLate", "goTherapy", "therapy"),
            widgetSuggestion("therapy", 600, 601),
        )
    }
}
