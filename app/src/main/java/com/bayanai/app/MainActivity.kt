package com.crashops.game

import android.os.Bundle
import android.content.Intent
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlin.math.hypot

private val Night = Color(0xFF090D12)
private val Panel = Color(0xFF151E28)
private val Gold = Color(0xFFFFC857)
private val Mint = Color(0xFF55D6BE)
private val White = Color(0xFFF4F6F8)

private data class Bot(val x: Float, val y: Float, val hp: Int = 2)

private fun createWave(wave: Int): List<Bot> {
    val count = 3 + (wave - 1).coerceAtMost(4)
    val toughness = 2 + (wave - 1) / 3
    return List(count) { index ->
        val x = .12f + ((index * 37 + wave * 13) % 76) / 100f
        val y = .10f + ((index * 23 + wave * 17) % 38) / 100f
        Bot(x, y, toughness)
    }
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { CrashOpsApp() }
    }
}

@Composable
private fun CrashOpsApp() {
    val context = LocalContext.current
    var inGame by remember { mutableStateOf(false) }
    var playerX by remember { mutableFloatStateOf(.5f) }
    var playerY by remember { mutableFloatStateOf(.78f) }
    var health by remember { mutableIntStateOf(100) }
    var ammo by remember { mutableIntStateOf(24) }
    var score by remember { mutableIntStateOf(0) }
    var wave by remember { mutableIntStateOf(1) }
    var bots by remember { mutableStateOf(createWave(1)) }
    var message by remember { mutableStateOf("المس الأهداف داخل ساحة التدريب") }

    fun resetGame() {
        playerX = .5f
        playerY = .78f
        health = 100
        ammo = 24
        score = 0
        wave = 1
        bots = createWave(1)
        message = "ابدأ التحرك واستهدف الأهداف"
        inGame = true
    }

    LaunchedEffect(inGame) {
        var damageClock = 0
        while (inGame && health > 0) {
            delay(120)
            if (bots.isEmpty()) {
                wave += 1
                bots = createWave(wave)
                message = "بدأت الجولة $wave"
            } else {
                var damage = 0
                bots = bots.map { bot ->
                    val dx = playerX - bot.x
                    val dy = playerY - bot.y
                    val distance = hypot(dx, dy).coerceAtLeast(.001f)
                    if (distance < .105f) {
                        damage += 1
                        bot
                    } else {
                        Bot(
                            (bot.x + dx / distance * .004f).coerceIn(.06f, .94f),
                            (bot.y + dy / distance * .004f).coerceIn(.08f, .90f),
                            bot.hp
                        )
                    }
                }
                if (damage > 0) {
                    damageClock += 1
                    if (damageClock >= 8) {
                        health = (health - damage).coerceAtLeast(0)
                        damageClock = 0
                    }
                } else {
                    damageClock = 0
                }
            }
            if (health <= 0) message = "انتهت الجولة — حاول مرة أخرى"
        }
    }

    MaterialTheme(colorScheme = darkColorScheme(primary = Gold, background = Night, surface = Panel, onSurface = White)) {
        Surface(Modifier.fillMaxSize(), color = Night) {
            if (!inGame) {
                Column(
                    Modifier.fillMaxSize().padding(24.dp),
                    verticalArrangement = Arrangement.Center,
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text("CRASH OPS", color = Gold, fontSize = 36.sp, fontWeight = FontWeight.Black)
                    Text("TACTICAL TRAINING", color = Mint, fontSize = 12.sp, letterSpacing = 3.sp)
                    Spacer(Modifier.height(36.dp))
                    Text("ساحة التدريب", color = White, fontSize = 25.sp, fontWeight = FontWeight.Bold)
                    Spacer(Modifier.height(10.dp))
                    Text(
                        "تدريب أوفلاين بموجات متدرجة وأهداف متحركة",
                        color = Color.LightGray,
                        fontSize = 14.sp
                    )
                    Spacer(Modifier.height(28.dp))
                    Button(
                        onClick = { context.startActivity(Intent(context, GodotGameActivity::class.java)) },
                        modifier = Modifier.fillMaxWidth().height(56.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Night),
                        shape = RoundedCornerShape(16.dp)
                    ) {
                        Text("ابدأ ساحة 3D", fontSize = 17.sp, fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(
                        onClick = { resetGame() },
                        modifier = Modifier.fillMaxWidth().height(52.dp),
                        shape = RoundedCornerShape(16.dp)
                    ) { Text("تجربة النموذج 2D", color = Mint) }
                    Spacer(Modifier.height(12.dp))
                    Text("نسخة تجريبية • Offline", color = Color.Gray, fontSize = 11.sp)
                }
            } else {
                Column(Modifier.fillMaxSize().padding(12.dp)) {
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column {
                            Text("CRASH OPS", color = Gold, fontWeight = FontWeight.Black, fontSize = 18.sp)
                            Text("TRAINING ARENA", color = Mint, fontSize = 9.sp, letterSpacing = 2.sp)
                        }
                        Text("النقاط: $score", color = White, fontWeight = FontWeight.Bold)
                    }
                    Spacer(Modifier.height(10.dp))
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        StatusPill("الصحة", "$health%", Mint, Modifier.weight(1f))
                        StatusPill("الطاقة", "$ammo / 24", Gold, Modifier.weight(1f))
                        StatusPill("الموجة", wave.toString(), White, Modifier.weight(1f))
                    }
                    Spacer(Modifier.height(10.dp))
                    Canvas(
                        Modifier.weight(1f).fillMaxWidth()
                            .background(Color(0xFF18242A), RoundedCornerShape(18.dp))
                            .pointerInput(bots, ammo, health) {
                                detectTapGestures { tap ->
                                    if (health > 0 && ammo > 0) {
                                        val hit = bots.indexOfFirst { bot ->
                                            hypot(tap.x / size.width - bot.x, tap.y / size.height - bot.y) < .075f
                                        }
                                        if (hit >= 0) {
                                            val target = bots[hit]
                                            if (target.hp <= 1) {
                                                bots = bots.filterIndexed { index, _ -> index != hit }
                                                score += 100
                                                message = "تم تسجيل الهدف — +100"
                                            } else {
                                                bots = bots.toMutableList().also {
                                                    it[hit] = target.copy(hp = target.hp - 1)
                                                }
                                                message = "تم تسجيل إصابة"
                                            }
                                        } else {
                                            message = "لم تصب الهدف — حاول مرة أخرى"
                                        }
                                        ammo -= 1
                                    } else if (ammo <= 0) {
                                        message = "أعد تعبئة الطاقة"
                                    }
                                }
                            }
                    ) {
                        val w = size.width
                        val h = size.height
                        for (i in 1..9) {
                            drawLine(Color(0xFF2C3B40), Offset(w * i / 10f, 0f), Offset(w * i / 10f, h), 1f)
                        }
                        for (i in 1..11) {
                            drawLine(Color(0xFF2C3B40), Offset(0f, h * i / 12f), Offset(w, h * i / 12f), 1f)
                        }
                        drawRoundRect(
                            Color(0xFF34434A),
                            topLeft = Offset(w * .12f, h * .42f),
                            size = androidx.compose.ui.geometry.Size(w * .19f, h * .07f),
                            cornerRadius = androidx.compose.ui.geometry.CornerRadius(12f)
                        )
                        drawRoundRect(
                            Color(0xFF34434A),
                            topLeft = Offset(w * .66f, h * .55f),
                            size = androidx.compose.ui.geometry.Size(w * .22f, h * .065f),
                            cornerRadius = androidx.compose.ui.geometry.CornerRadius(12f)
                        )
                        bots.forEach { bot ->
                            val center = Offset(bot.x * w, bot.y * h)
                            drawCircle(Color(0x5533D6B0), 27f, center)
                            drawCircle(Color(0xFFE45B5B), 15f, center)
                            drawCircle(Color.White, 4f, center)
                        }
                        val player = Offset(playerX * w, playerY * h)
                        drawCircle(Color(0x55FFC857), 30f, player)
                        drawCircle(Gold, 17f, player)
                        drawCircle(Night, 6f, player)
                        drawLine(White, Offset(player.x, player.y - 6f), Offset(player.x, player.y - 28f), 4f)
                    }
                    Spacer(Modifier.height(8.dp))
                    Text(message, color = Gold, fontSize = 12.sp, modifier = Modifier.align(Alignment.CenterHorizontally))
                    Spacer(Modifier.height(8.dp))
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceEvenly,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            ControlButton("↑") { playerY = (playerY - .045f).coerceAtLeast(.08f) }
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                ControlButton("←") { playerX = (playerX - .045f).coerceAtLeast(.06f) }
                                ControlButton("↓") { playerY = (playerY + .045f).coerceAtMost(.92f) }
                                ControlButton("→") { playerX = (playerX + .045f).coerceAtMost(.94f) }
                            }
                        }
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Button(
                                onClick = { ammo = 24; message = "تمت إعادة تعبئة الطاقة" },
                                colors = ButtonDefaults.buttonColors(containerColor = Panel)
                            ) { Text("RELOAD", color = Gold) }
                            Button(
                                onClick = { inGame = false },
                                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF633B3B))
                            ) { Text("إنهاء الجولة") }
                        }
                    }
                    if (health <= 0) {
                        Button(onClick = { resetGame() }, modifier = Modifier.fillMaxWidth()) {
                            Text("إعادة المحاولة")
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun StatusPill(label: String, value: String, tint: Color, modifier: Modifier = Modifier) {
    Surface(modifier, color = Panel, shape = RoundedCornerShape(12.dp)) {
        Column(Modifier.padding(10.dp)) {
            Text(label, color = Color.LightGray, fontSize = 10.sp)
            Text(value, color = tint, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        }
    }
}

@Composable
private fun ControlButton(label: String, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        modifier = Modifier.size(52.dp).padding(2.dp),
        contentPadding = PaddingValues(0.dp),
        colors = ButtonDefaults.buttonColors(containerColor = Panel),
        shape = RoundedCornerShape(13.dp)
    ) {
        Text(label, color = Gold, fontSize = 22.sp, fontWeight = FontWeight.Bold)
    }
}
