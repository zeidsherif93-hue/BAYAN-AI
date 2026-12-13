package com.bayanai.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class ArabicAnalyzerTest {
    @Test fun emptyInputShowsGuidance() {
        assertFalse(ArabicAnalyzer.analyze("").summary.isBlank())
    }
    @Test fun arabicTextIsSplitIntoWords() {
        val result = ArabicAnalyzer.analyze("العلم نور")
        assertEquals(2, result.words.size)
        assertEquals("العلم", result.words[0].word)
    }
}