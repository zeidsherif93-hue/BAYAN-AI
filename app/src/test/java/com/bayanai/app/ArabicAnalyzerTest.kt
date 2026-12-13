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

    @Test fun marksPossiblePastVerbsWithoutClaimingCertainty() {
        val result = ArabicAnalyzer.analyze("ذهب الطالب")
        assertEquals("فعل ماضٍ محتمل", result.words[0].role)
        assertTrue(result.note.contains("ليس إعرابًا آليًا نهائيًا"))
    }

    @Test fun createsAllAnalysisSections() {
        val result = ArabicAnalyzer.analyze("العلم نور والحياة أمل")
        assertTrue(result.syntax.isNotEmpty())
        assertTrue(result.morphology.isNotEmpty())
        assertTrue(result.rhetoric.isNotEmpty())
        assertTrue(result.vocabulary.isNotEmpty())
        assertFalse(result.literaryReading.isBlank())
    }

    @Test fun reportsAmbiguityInsteadOfInventingCertainIraab() {
        val result = ArabicAnalyzer.analyze("في طريق العلم")
        assertTrue(result.note.contains("ليس ذكاءً اصطناعيًا"))
        assertTrue(result.words.any { it.caseOrForm.contains("محتمل") || it.caseOrForm.contains("غير محسوم") })
    }

    @Test fun preservesOriginalPunctuationInDisplayedWord() {
        val result = ArabicAnalyzer.analyze("العلم، نور.")
        assertEquals("العلم،", result.words[0].word)
        assertEquals("نور.", result.words[1].word)
    }
}
