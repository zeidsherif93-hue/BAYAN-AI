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

    @Test fun recognizesDiacritizedWordsForLookupButPreservesDisplay() {
        val result = ArabicAnalyzer.analyze("ذَهَبَ الطالبُ")
        assertEquals("ذَهَبَ", result.words[0].word)
        assertEquals("فعل ماضٍ محتمل", result.words[0].role)
    }

    @Test fun recognizesCommonPresentVerbAsPossible() {
        val result = ArabicAnalyzer.analyze("يكتب الطالب")
        assertEquals("فعل مضارع محتمل", result.words[0].role)
    }

    @Test fun identifiesPossiblePrepositionalNoun() {
        val result = ArabicAnalyzer.analyze("في المدرسة")
        assertEquals("اسم مجرور محتمل", result.words[1].role)
    }

    @Test fun marksPossiblePastVerbsWithoutClaimingCertainty() {
        val result = ArabicAnalyzer.analyze("ذهب الطالب")
        assertEquals("فعل ماضٍ محتمل", result.words[0].role)
        assertTrue(result.note.contains("ليس إعرابًا آليًا نهائيًا"))
    }

    @Test fun preservesOriginalPunctuationInDisplayedWord() {
        val result = ArabicAnalyzer.analyze("العلم، نور.")
        assertEquals("العلم،", result.words[0].word)
        assertEquals("نور.", result.words[1].word)
    }

    @Test fun addsCautiousSentenceStructureHint() {
        val result = ArabicAnalyzer.analyze("ذهب الطالب")
        assertTrue(result.structureHint.contains("تركيبًا فعليًا"))
    }
}
