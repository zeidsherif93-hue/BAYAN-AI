package com.bayanai.app

import android.os.Bundle
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalContext

private val Ink = Color(0xFF101114)
private val Panel = Color(0xFF1B1C20)
private val Gold = Color(0xFFD8B66A)
private val Ivory = Color(0xFFF3EBDD)
private val Muted = Color(0xFFAAA49A)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val store = AnalysisStore(applicationContext)
        setContent { BayanApp(store) }
    }
}

@Composable
private fun BayanApp(store: AnalysisStore) {
    var input by remember { mutableStateOf("") }
    var result by remember { mutableStateOf<AnalysisResult?>(null) }
    var page by remember { mutableStateOf("التحليل") }
    var selectedWord by remember { mutableStateOf<WordAnalysis?>(null) }
    var history by remember { mutableStateOf(store.history()) }
    var favorites by remember { mutableStateOf(store.favorites()) }
    var message by remember { mutableStateOf<String?>(null) }
    val context = LocalContext.current

    fun analyze(text: String) {
        input = text
        result = ArabicAnalyzer.analyze(text)
        selectedWord = null
        if (text.isNotBlank()) {
            store.addHistory(text)
            history = store.history()
        }
        page = "التحليل"
    }

    MaterialTheme(colorScheme = darkColorScheme(primary = Gold, background = Ink, surface = Panel, onSurface = Ivory)) {
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
            Scaffold(containerColor = Ink, bottomBar = {
                NavigationBar(containerColor = Panel) {
                    listOf("التحليل", "السجل", "المفضلة", "الإعدادات").forEach { item ->
                        NavigationBarItem(
                            selected = page == item,
                            onClick = { page = item; message = null },
                            icon = { Icon(when(item) {
                                "السجل" -> Icons.Default.History
                                "المفضلة" -> Icons.Default.Bookmark
                                "الإعدادات" -> Icons.Default.Settings
                                else -> Icons.Default.AutoAwesome
                            }, contentDescription = item) },
                            label = { Text(item) },
                            colors = NavigationBarItemDefaults.colors(selectedIconColor = Gold, selectedTextColor = Gold, indicatorColor = Gold.copy(alpha = .15f), unselectedIconColor = Muted, unselectedTextColor = Muted)
                        )
                    }
                }
            }) { padding ->
                Column(Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(20.dp)) {
                    Spacer(Modifier.height(18.dp))
                    Text("بَيَان", color = Gold, fontSize = 34.sp, fontWeight = FontWeight.Bold)
                    Text("BAYAN AI  •  رفيق اللغة العربية", color = Muted, fontSize = 12.sp)
                    Spacer(Modifier.height(24.dp))
                    when (page) {
                        "التحليل" -> {
                            Text("افهم النص من جذوره", color = Ivory, fontSize = 23.sp, fontWeight = FontWeight.SemiBold)
                            Text("تحليل عربي محلي — دون مفتاح API مدفوع", color = Muted, fontSize = 13.sp)
                            Spacer(Modifier.height(18.dp))
                            OutlinedTextField(
                                value = input, onValueChange = { input = it },
                                modifier = Modifier.fillMaxWidth().heightIn(min = 145.dp),
                                placeholder = { Text("اكتب جملة أو فقرة باللغة العربية…", color = Muted) },
                                colors = OutlinedTextFieldDefaults.colors(focusedBorderColor = Gold, unfocusedBorderColor = Color(0xFF55504A), focusedTextColor = Ivory, unfocusedTextColor = Ivory, cursorColor = Gold),
                                shape = RoundedCornerShape(18.dp)
                            )
                            Spacer(Modifier.height(12.dp))
                            Button(onClick = { analyze(input) }, modifier = Modifier.fillMaxWidth().height(54.dp), colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Ink), shape = RoundedCornerShape(16.dp)) {
                                Icon(Icons.Default.AutoAwesome, contentDescription = null)
                                Spacer(Modifier.width(8.dp))
                                Text("حلّل النص", fontWeight = FontWeight.Bold, fontSize = 16.sp)
                            }
                            result?.let { data ->
                                Spacer(Modifier.height(20.dp))
                                Surface(color = Panel, shape = RoundedCornerShape(18.dp), modifier = Modifier.fillMaxWidth()) {
                                    Column(Modifier.padding(16.dp)) {
                                        Text("خلاصة التحليل", color = Gold, fontWeight = FontWeight.Bold)
                                        Text(data.summary, color = Ivory)
                                        Spacer(Modifier.height(10.dp))
                                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                            OutlinedButton(onClick = {
                                                val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                                                val copiedText = buildString {
                                                    append(data.summary).append("\n")
                                                    data.words.forEach { append(it.word).append(" — ").append(it.role).append(": ").append(it.explanation).append("\n") }
                                                    append(data.note)
                                                }
                                                clipboard.setPrimaryClip(ClipData.newPlainText("BAYAN AI", copiedText))
                                                message = "تم نسخ التحليل"
                                            }) {
                                                Icon(Icons.Default.ContentCopy, contentDescription = null)
                                                Spacer(Modifier.width(6.dp))
                                                Text("نسخ")
                                            }
                                            OutlinedButton(onClick = {
                                                val shareText = buildString {
                                                    append("تحليل BAYAN AI\n").append(data.summary).append("\n")
                                                    data.words.forEach { append(it.word).append(" — ").append(it.role).append("\n") }
                                                    append(data.note)
                                                }
                                                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                                    type = "text/plain"
                                                    putExtra(Intent.EXTRA_TEXT, shareText)
                                                }
                                                context.startActivity(Intent.createChooser(sendIntent, "مشاركة التحليل"))
                                            }) {
                                                Icon(Icons.Default.Share, contentDescription = null)
                                                Spacer(Modifier.width(6.dp))
                                                Text("مشاركة")
                                            }
                                        }
                                        Spacer(Modifier.height(12.dp))
                                        Row(verticalAlignment = Alignment.CenterVertically) {
                                            Text("تحليل الكلمات", color = Gold, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                                            TextButton(onClick = {
                                                val added = store.toggleFavorite(input)
                                                favorites = store.favorites()
                                                message = if (added) "أُضيف النص إلى المفضلة" else "أُزيل النص من المفضلة"
                                            }) {
                                                Icon(Icons.Default.BookmarkAdd, contentDescription = null, tint = Gold)
                                                Text("المفضلة", color = Gold)
                                            }
                                        }
                                        data.words.forEach { item ->
                                            Row(Modifier.fillMaxWidth().padding(vertical = 4.dp).clickable { selectedWord = item }.padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
                                                Text(item.word, color = Gold, modifier = Modifier.weight(1f), fontWeight = FontWeight.Bold)
                                                Text(item.role, color = Muted, fontSize = 12.sp)
                                            }
                                            HorizontalDivider(color = Color(0xFF34353A))
                                        }
                                        selectedWord?.let { item ->
                                            Spacer(Modifier.height(10.dp))
                                            Text("ملاحظة: " + item.word, color = Gold, fontWeight = FontWeight.Bold)
                                            Text(item.explanation, color = Ivory)
                                        }
                                        Spacer(Modifier.height(12.dp))
                                        Text(data.note, color = Muted, fontSize = 12.sp)
                                        message?.let { Text(it, color = Gold, fontSize = 12.sp) }
                                    }
                                }
                            }
                        }
                        "السجل", "المفضلة" -> {
                            val items = if (page == "السجل") history else favorites
                            Surface(color = Panel, shape = RoundedCornerShape(20.dp), modifier = Modifier.fillMaxWidth()) {
                                Column(Modifier.padding(18.dp)) {
                                    Text(if (page == "السجل") "آخر التحليلات" else "النصوص المفضلة", color = Gold, fontSize = 22.sp, fontWeight = FontWeight.Bold)
                                    Spacer(Modifier.height(8.dp))
                                    if (items.isEmpty()) {
                                        Text(if (page == "السجل") "لم تُجرَ تحليلات بعد." else "لم تحفظ نصوصًا في المفضلة بعد.", color = Muted)
                                    } else {
                                        items.forEach { saved ->
                                            Row(Modifier.fillMaxWidth().clickable { analyze(saved) }.padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                                                Text(saved, color = Ivory, modifier = Modifier.weight(1f), maxLines = 2)
                                                Icon(Icons.Default.ChevronLeft, contentDescription = "فتح", tint = Gold)
                                            }
                                            HorizontalDivider(color = Color(0xFF34353A))
                                        }
                                    }
                                }
                            }
                        }
                        else -> {
                            Surface(color = Panel, shape = RoundedCornerShape(20.dp), modifier = Modifier.fillMaxWidth()) {
                                Column(Modifier.padding(20.dp)) {
                                    Text("الإعدادات", color = Gold, fontSize = 22.sp, fontWeight = FontWeight.Bold)
                                    Spacer(Modifier.height(8.dp))
                                    Text("يُحفظ السجل والمفضلة محليًا على هذا الجهاز. لا يتطلب التطبيق حسابًا أو مفتاح API.", color = Muted)
                                    Spacer(Modifier.height(12.dp))
                                    Text("إصدار تأسيسي قيد التطوير — لا تزال أدوات التحليل المتقدم وOCR والنسخ الاحتياطي قيد التنفيذ.", color = Muted, fontSize = 12.sp)
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(24.dp))
                }
            }
        }
    }
}
