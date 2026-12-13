package com.bayanai.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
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

    @Test fun recognizesCommonParticlesAndPronouns() {
        val result = ArabicAnalyzer.analyze("هو في المدرسة")
        assertEquals("ضمير منفصل", result.words[0].role)
        assertEquals("حرف جر", result.words[1].role)
    }

    @Test fun identifiesLikelyVerbalSentence() {
        val result = ArabicAnalyzer.analyze("ذهب الطالب")
        assertTrue(result.sections.first().items.first().contains("جملة فعلية"))
    }

    @Test fun returnsMultipleAnalysisDimensions() {
        val result = ArabicAnalyzer.analyze("العلم نور")
        val titles = result.sections.map { it.title }
        assertTrue(titles.contains("التراكيب والإعراب المحتمل"))
        assertTrue(titles.contains("البلاغة والصور البيانية"))
        assertTrue(titles.contains("الصرف والاشتقاق"))
        assertTrue(titles.contains("المعنى العام والفكرة الأدبية"))
    }

    @Test fun preservesOriginalPunctuationInDisplayedWord() {
        val result = ArabicAnalyzer.analyze("العلم، نور.")
        assertEquals("العلم،", result.words[0].word)
        assertEquals("نور.", result.words[1].word)
    }

    @Test fun removesTashkeelForRuleLookupButPreservesDisplay() {
        val result = ArabicAnalyzer.analyze("فِي المدرسة")
        assertEquals("فِي", result.words[0].word)
        assertEquals("حرف جر", result.words[0].role)
    }
}
