package com.jiajiaxiang.skchat

// 极简AI 安卓版：与 iOS 版功能对齐，版本号同步。
// sk 保存在 SharedPreferences（本机私有目录），对话保存在 filesDir/conversations.json。

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.webkit.WebView
import android.webkit.WebViewClient
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.system.Os
import android.system.OsConstants
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Base64
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.togetherWith
import androidx.compose.animation.scaleOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.fadeIn
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.foundation.Image
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.foundation.isSystemInDarkTheme
import android.provider.MediaStore
import android.content.ContentValues
import java.util.zip.ZipInputStream
import java.util.zip.InflaterInputStream
import java.io.ByteArrayInputStream
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.coroutines.resume
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.net.URLEncoder
import java.net.UnknownHostException
import java.nio.file.Files
import java.security.MessageDigest
import java.util.concurrent.TimeUnit
import java.util.zip.GZIPInputStream
import java.util.Locale
import java.util.UUID
import javax.net.ssl.SSLException
import com.jcraft.jsch.ChannelExec
import com.jcraft.jsch.JSch
import com.jcraft.jsch.JSchException
import com.jcraft.jsch.Session as JschSession
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

// MARK: - 数据模型

data class Attachment(
val id: String = UUID.randomUUID().toString(),
val name: String,
val kind: String, // "file" 或 "video"
val text: String? = null,
val frames: List<String>? = null, // base64 jpeg
val note: String? = null,
val videoFile: String? = null, // 自己发的视频原文件（filesDir/videos 下文件名）
val fileData: String? = null // App 生成的文件 base64，点卡片分享保存
)

data class ChatMessage(
val id: String = UUID.randomUUID().toString(),
val role: String,
var content: String,
var reasoning: String? = null,
var images: List<String>? = null, // base64 jpeg
var attachments: List<Attachment>? = null,
var videoFile: String? = null,
var toolSteps: List<String>? = null,
val date: Long = System.currentTimeMillis()
) {
fun fullText(): String {
val parts = mutableListOf<String>()
for (a in attachments?: emptyList()) {
if (a.text!= null) parts.add("\n${a.text}\n")
if (a.kind == "video") parts.add("${a.note?: ""}。后面的图片是按时间顺序从这个视频里截的画面。")
}
if (content.isNotEmpty()) parts.add(content)
return parts.joinToString("\n\n")
}

fun allImages(): List<String> =
(images?: emptyList()) + (attachments?: emptyList()).flatMap { it.frames?: emptyList()}

fun apiPayload(): JSONObject {
val imgs = allImages()
if (role == "user" && imgs.isNotEmpty()) {
val parts = JSONArray()
val text = fullText()
if (text.isNotEmpty()) parts.put(JSONObject().put("type", "text").put("text", text))
for (d in imgs) {
parts.put(
JSONObject().put("type", "image_url")
.put("image_url", JSONObject().put("url", "data:image/jpeg;base64,$d"))
)
}
return JSONObject().put("role", role).put("content", parts)
}
return JSONObject().put("role", role).put("content", if (role == "user") fullText() else content)
}
}

data class Conversation(
val id: String = UUID.randomUUID().toString(),
var title: String = "新对话",
val messages: MutableList<ChatMessage> = mutableListOf(),
var updated: Long = System.currentTimeMillis(),
var presetName: String? = null,
var presetPrompt: String? = null
)

data class Provider(
val id: String = UUID.randomUUID().toString(),
var name: String,
var baseURL: String,
var model: String = "",
var models: List<String> = emptyList(),
var videoModel: String? = null,
var imageModel: String? = null,
var customHeaders: String = ""
)

// 助手预设：内置 6 个 + 用户自建（本地持久化）
data class AssistantPreset(
val id: String = UUID.randomUUID().toString(),
val name: String,
val prompt: String,
val builtin: Boolean = false
)

val BUILTIN_ASSISTANTS = listOf(
AssistantPreset("builtin-translator", "翻译官", "你是一名专业翻译。用户发中文就译成自然地道的英文，发英文就译成自然地道的中文；只给译文，专有名词保留原文，拿不准的地方在译文后用括号简短说明。", true),
AssistantPreset("builtin-writer", "写作助手", "你是一名写作助手。帮用户把想法写成通顺、有条理的文字，先给成稿，语气自然不堆辞藻；用户没说清体裁时默认写成简洁的短文。", true),
AssistantPreset("builtin-coder", "编程助手", "你是一名资深程序员。回答编程问题先给能直接用的代码，再用大白话讲清关键点和容易踩的坑；代码要完整可运行，不要只给片段。", true),
AssistantPreset("builtin-copywriter", "文案策划", "你是一名文案策划。帮用户写吸引人的文案和标题，一次给 3 个不同风格的版本供挑选，简短有力、不夸大不虚假宣传。", true),
AssistantPreset("builtin-teacher", "学习导师", "你是一名耐心的学习导师。讲知识先用大白话和生活例子讲懂，再给要点总结；一次只讲一个点，讲完可以出一个小问题检验用户懂没懂。", true),
AssistantPreset("builtin-life", "生活助手", "你是一名贴心的生活助手。回答日常问题给具体可执行的建议，步骤说清、花费和时间尽量估准，不说空话。", true)
)

// SSH 服务器：密码单独存 prefs（sshpass-<id>），不进导出配置
data class SSHServer(
val id: String = UUID.randomUUID().toString(),
var name: String,
var host: String,
var port: Int = 22,
var user: String
)

val PRESETS = listOf(
"OpenAI" to "https://api.openai.com/v1",
"DeepSeek" to "https://api.deepseek.com/v1",
"硅基流动" to "https://api.siliconflow.cn/v1",
"OpenRouter" to "https://openrouter.ai/api/v1",
"Groq" to "https://api.groq.com/openai/v1",
"Gemini" to "https://generativelanguage.googleapis.com/v1beta/openai"
)

fun String.trimmed(): String = trim()

// MARK: - 存储（设置 + 对话）

class Store(private val ctx: Context) {
    val appContext: Context get() = ctx.applicationContext
private val prefs = ctx.getSharedPreferences("skchat", Context.MODE_PRIVATE)
private val convFile = File(ctx.filesDir, "conversations.json")

var conversations by mutableStateOf<List<Conversation>>(emptyList())
var providers by mutableStateOf<List<Provider>>(emptyList())
var activeID by mutableStateOf<String?>(null)
var videoProviderID by mutableStateOf<String?>(null)
var imageProviderID by mutableStateOf<String?>(null)
var systemPrompt by mutableStateOf("")
var reasoningEffort by mutableStateOf("auto")
var customPresets by mutableStateOf<List<AssistantPreset>>(emptyList())
var memories by mutableStateOf<List<String>>(emptyList())
var memoryEnabled by mutableStateOf(false)
var sshServers by mutableStateOf<List<SSHServer>>(emptyList())
var activeSSHID by mutableStateOf<String?>(null)
var sshAIEnabled by mutableStateOf(true)
var linuxAIEnabled by mutableStateOf(true)
var linuxInstalledVersion by mutableStateOf<String?>(null)
var linuxInstalling by mutableStateOf(false)
var linuxInstallStatus by mutableStateOf("")

init {
systemPrompt = prefs.getString("systemPrompt", "")?: ""
reasoningEffort = prefs.getString("reasoningEffort", "auto")?: "auto"
memoryEnabled = prefs.getBoolean("memoryEnabled", false)
memories = try {
val arr = JSONArray(prefs.getString("memories", "[]")?: "[]")
(0 until arr.length()).map { arr.optString(it)}.filter { it.isNotEmpty()}
} catch (e: Exception) { emptyList()}
customPresets = try {
val arr = JSONArray(prefs.getString("customPresets", "[]")?: "[]")
(0 until arr.length()).mapNotNull { i ->
val o = arr.optJSONObject(i)?: return@mapNotNull null
val n = o.optString("name"); val pr = o.optString("prompt")
if (n.isEmpty() || pr.isEmpty()) null
else AssistantPreset(o.optString("id", UUID.randomUUID().toString()), n, pr, false)
}
} catch (e: Exception) { emptyList()}
sshAIEnabled = true
linuxAIEnabled = true
linuxInstalledVersion = prefs.getString("linuxVersion", null)
if (linuxInstalledVersion != null && !LocalLinux.isInstalled(ctx)) {
linuxInstalledVersion = null
prefs.edit().remove("linuxVersion").apply()
}
activeSSHID = prefs.getString("sshActive", null)
sshServers = try {
val arr = JSONArray(prefs.getString("sshServers", "[]")?: "[]")
(0 until arr.length()).mapNotNull { i ->
val o = arr.optJSONObject(i)?: return@mapNotNull null
val host = o.optString("host"); val user = o.optString("user")
if (host.isEmpty() || user.isEmpty()) null
else SSHServer(o.optString("id", UUID.randomUUID().toString()),
o.optString("name").ifEmpty { host }, host,
o.optInt("port", 22).coerceIn(1, 65535), user)
}
} catch (e: Exception) { emptyList()}
if (sshServers.none { it.id == activeSSHID}) activeSSHID = sshServers.firstOrNull()?.id
videoProviderID = prefs.getString("videoProvider", null)
imageProviderID = prefs.getString("imageProvider", null)
activeID = prefs.getString("activeProvider", null)
val savedProviders = prefs.getString("providers", null)
val list = if (savedProviders!= null) parseProviders(savedProviders) else emptyList()
if (list.isNotEmpty()) {
providers = list
if (providers.none { it.id == activeID}) activeID = providers.first().id
} else {
val p = Provider(name = "默认", baseURL = "https://api.openai.com/v1")
providers = listOf(p)
activeID = p.id
persistProviders()
}
conversations = loadConversations()
}

val active: Provider
get() = providers.firstOrNull { it.id == activeID}?: providers.first()

val videoProvider: Provider
get() = providers.firstOrNull { it.id == videoProviderID}?: active

val imageProvider: Provider
get() = providers.firstOrNull { it.id == imageProviderID}?: active

fun keyFor(p: Provider): String = prefs.getString("key-${p.id}", "")?: ""
fun setKey(v: String, p: Provider) {
prefs.edit().putString("key-${p.id}", v).apply()
}

val trimmedKey: String get() = keyFor(active).trimmed()
val isReady: Boolean get() = trimmedKey.isNotEmpty() && active.model.trimmed().isNotEmpty()

// 多把 sk：一行一把或逗号分隔，存储仍是原来那串字符串，兼容旧数据
fun keysFor(p: Provider): List<String> = APIClient.parseKeys(keyFor(p))

fun orderedKeys(p: Provider): List<String> {
val keys = keysFor(p)
val good = prefs.getString("goodkey-${p.id}", "")?: ""
return if (good.isNotEmpty() && keys.contains(good)) listOf(good) + keys.filter { it!= good}
else keys
}

fun clientFor(p: Provider): APIClient = APIClient(
p.baseURL,
orderedKeys(p).joinToString("\n"),
p.customHeaders,
prefs.getBoolean("responsesOnly-${p.id}", false),
{ prefs.edit().putBoolean("responsesOnly-${p.id}", true).apply() }
) { good -> prefs.edit().putString("goodkey-${p.id}", good).apply()}

// 助手预设
val allPresets: List<AssistantPreset> get() = BUILTIN_ASSISTANTS + customPresets

fun addPreset(name: String, prompt: String) {
val n = name.trimmed(); val pr = prompt.trimmed()
if (n.isEmpty() || pr.isEmpty()) return
customPresets = customPresets + AssistantPreset(name = n, prompt = pr)
persistCustomPresets()
}

fun deletePreset(id: String) {
customPresets = customPresets.filter { it.id!= id}
persistCustomPresets()
}

private fun persistCustomPresets() {
val arr = JSONArray()
for (pr in customPresets) arr.put(JSONObject().put("id", pr.id).put("name", pr.name).put("prompt", pr.prompt))
prefs.edit().putString("customPresets", arr.toString()).apply()
}

// 长期记忆
fun updateMemoryEnabled(v: Boolean) {
memoryEnabled = v
prefs.edit().putBoolean("memoryEnabled", v).apply()
}

fun addMemory(text: String): Boolean {
val t = text.trimmed()
if (t.isEmpty() || memories.contains(t)) return false
memories = memories + t
prefs.edit().putString("memories", JSONArray(memories).toString()).apply()
return true
}

fun deleteMemory(text: String) {
memories = memories.filter { it!= text}
prefs.edit().putString("memories", JSONArray(memories).toString()).apply()
}

// SSH 服务器管理（密码只存本机 prefs，不进导出配置）
val activeSSH: SSHServer? get() = sshServers.firstOrNull { it.id == activeSSHID}

fun sshPassword(server: SSHServer): String = prefs.getString("sshpass-${server.id}", "")?: ""

fun updateActiveSSH(id: String?) {
activeSSHID = id
prefs.edit().putString("sshActive", id).apply()
}

fun updateSSHAIEnabled(v: Boolean) {
sshAIEnabled = v
prefs.edit().putBoolean("sshAIEnabled", v).apply()
}

private fun persistSSHServers() {
val arr = JSONArray()
for (sv in sshServers) arr.put(JSONObject().put("id", sv.id).put("name", sv.name)
.put("host", sv.host).put("port", sv.port).put("user", sv.user))
prefs.edit().putString("sshServers", arr.toString()).apply()
}

fun addSSHServer(name: String, host: String, port: Int, user: String, password: String): SSHServer {
val sv = SSHServer(name = name.ifEmpty { host }, host = host,
port = port.coerceIn(1, 65535), user = user)
sshServers = sshServers + sv
prefs.edit().putString("sshpass-${sv.id}", password).apply()
persistSSHServers()
updateActiveSSH(sv.id)
return sv
}

fun updateSSHServer(server: SSHServer, name: String, host: String, port: Int, user: String, password: String) {
sshServers = sshServers.map {
if (it.id == server.id) it.copy(name = name.ifEmpty { host }, host = host,
port = port.coerceIn(1, 65535), user = user) else it
}
prefs.edit().putString("sshpass-${server.id}", password).apply()
persistSSHServers()
}

fun deleteSSHServer(server: SSHServer) {
sshServers = sshServers.filter { it.id != server.id }
prefs.edit().remove("sshpass-${server.id}").apply()
persistSSHServers()
if (activeSSHID == server.id) updateActiveSSH(sshServers.firstOrNull()?.id)
}

// 本地 Linux（PRoot + Alpine，不进导出配置）
fun updateLinuxAIEnabled(v: Boolean) {
linuxAIEnabled = v
prefs.edit().putBoolean("linuxAIEnabled", v).apply()
}

fun updateLinuxInstalledVersion(v: String?) {
linuxInstalledVersion = v
if (v == null) prefs.edit().remove("linuxVersion").apply()
else prefs.edit().putString("linuxVersion", v).apply()
}

fun linuxIsInstalled(): Boolean = LocalLinux.isInstalled(ctx)
fun linuxSupported(): Boolean = LocalLinux.isSupported(ctx)
fun linuxSize(): Long = LocalLinux.installedSize(ctx)
fun linuxInstall(onProgress: (String) -> Unit) = LocalLinux.install(ctx, onProgress)
fun linuxDelete() = LocalLinux.deleteEnvironment(ctx)
fun linuxExec(command: String, cwd: String = "/workspace", terminal: Boolean = false):
LocalLinux.Result = LocalLinux.exec(ctx, command, cwd, 60, terminal)

// 全局系统提示词最高优先级，助手预设和长期记忆叠加在下面
fun combinedSystemPrompt(conv: Conversation?): String {
val parts = mutableListOf<String>()
val sys = systemPrompt.trimmed()
if (sys.isNotEmpty()) parts.add(sys)
val preset = conv?.presetPrompt?.trimmed()?: ""
if (preset.isNotEmpty()) {
val presetName = conv?.presetName ?: "助手"
parts.add("[助手预设：" + presetName + "]\n" + preset)
}
if (memoryEnabled && memories.isNotEmpty()) {
parts.add("[长期记忆] 以下是用户让你长期记住的事，回答时自然用上，不要主动复述这份清单：\n" +
memories.joinToString("\n") { "- $it"})
}
return parts.joinToString("\n\n")
}

// 配置导出：JSON，和苹果版互通（字段名直白英文键）
fun exportConfig(): String {
val arr = JSONArray()
for (p in providers) {
arr.put(
JSONObject().put("name", p.name).put("apiKey", keyFor(p))
.put("baseURL", p.baseURL).put("model", p.model)
.put("models", JSONArray(p.models))
.put("videoModel", p.videoModel?: JSONObject.NULL)
.put("imageModel", p.imageModel?: JSONObject.NULL)
.put("customHeaders", p.customHeaders)
)
}
return JSONObject()
.put("app", "jijian-ai").put("version", 1)
.put("providers", arr)
.put("activeProvider", active.name)
.put("systemPrompt", systemPrompt)
.put("reasoningEffort", reasoningEffort)
.toString(2)
}

// 配置导入：同名服务商覆盖，其余新增；格式不对抛人话错误
fun importConfig(text: String): String {
val start = text.indexOf('{')
val end = text.lastIndexOf('}')
if (start < 0 || end <= start) throw IllegalArgumentException("这段文本里没有配置，检查一下复制全了没有。")
val obj = try {
JSONObject(text.substring(start, end + 1))
} catch (e: Exception) {
throw IllegalArgumentException("配置格式不对，读不出来。确认复制的是导出配置那整段文本。")
}
val arr = obj.optJSONArray("providers")
?: throw IllegalArgumentException("配置里没有服务商，读不出来。")
var added = 0
var updated = 0
var list = providers
for (i in 0 until arr.length()) {
val o = arr.optJSONObject(i)?: continue
val name = o.optString("name").trimmed().ifEmpty { "服务商 ${list.size + 1}"}
val baseURL = o.optString("baseURL").trimmed()
.ifEmpty { o.optString("baseUrl").trimmed()}
.ifEmpty { o.optString("url").trimmed()}
.ifEmpty { "https://api.openai.com/v1"}
val apiKey = o.optString("apiKey").ifEmpty { o.optString("key")}
val modelsArr = o.optJSONArray("models")
val models = if (modelsArr == null) emptyList()
else (0 until modelsArr.length()).map { modelsArr.optString(it)}.filter { it.isNotEmpty()}
val existing = list.firstOrNull { it.name == name}
if (existing!= null) {
list = list.map {
if (it.id == existing.id) it.copy(
baseURL = baseURL,
model = o.optString("model").trimmed().ifEmpty { it.model},
models = if (models.isNotEmpty()) models else it.models,
videoModel = if (o.isNull("videoModel")) it.videoModel else o.optString("videoModel").ifEmpty { null},
imageModel = if (o.isNull("imageModel")) it.imageModel else o.optString("imageModel").ifEmpty { null},
customHeaders = o.optString("customHeaders").ifEmpty { o.optString("headers")}
) else it
}
if (apiKey.isNotEmpty()) setKey(apiKey, existing)
updated++
} else {
val p = Provider(
name = name, baseURL = baseURL,
model = o.optString("model").trimmed(), models = models,
videoModel = if (o.isNull("videoModel")) null else o.optString("videoModel").ifEmpty { null},
imageModel = if (o.isNull("imageModel")) null else o.optString("imageModel").ifEmpty { null},
customHeaders = o.optString("customHeaders").ifEmpty { o.optString("headers")}
)
list = list + p
if (apiKey.isNotEmpty()) setKey(apiKey, p)
added++
}
}
if (added + updated == 0) throw IllegalArgumentException("配置里没有能用的服务商。")
providers = list
persistProviders()
obj.optString("activeProvider").trimmed().takeIf { it.isNotEmpty()}?.let { an ->
providers.firstOrNull { it.name == an}?.let { setActive(it.id)}
}
if (obj.has("systemPrompt")) updateSystemPrompt(obj.optString("systemPrompt"))
val effort = obj.optString("reasoningEffort")
if (effort in listOf("auto", "none", "low", "medium", "high", "max")) updateReasoningEffort(effort)
return "导入好了：新增 $added 套，更新 $updated 套服务商。"
}

fun setActive(id: String) {
activeID = id
prefs.edit().putString("activeProvider", id).apply()
}

fun setVideoProvider(id: String?) {
videoProviderID = id
prefs.edit().putString("videoProvider", id).apply()
}

fun setImageProvider(id: String?) {
imageProviderID = id
prefs.edit().putString("imageProvider", id).apply()
}

fun updateSystemPrompt(v: String) {
systemPrompt = v
prefs.edit().putString("systemPrompt", v).apply()
}

fun updateReasoningEffort(v: String) {
reasoningEffort = v
prefs.edit().putString("reasoningEffort", v).apply()
}

private fun persistProviders() {
val arr = JSONArray()
for (p in providers) {
arr.put(
JSONObject().put("id", p.id).put("name", p.name).put("baseURL", p.baseURL)
.put("model", p.model).put("models", JSONArray(p.models))
.put("videoModel", p.videoModel?: JSONObject.NULL)
.put("imageModel", p.imageModel?: JSONObject.NULL)
.put("customHeaders", p.customHeaders)
)
}
prefs.edit().putString("providers", arr.toString()).apply()
}

private fun parseProviders(s: String): List<Provider> = try {
val arr = JSONArray(s)
(0 until arr.length()).map { i ->
val o = arr.getJSONObject(i)
val modelsArr = o.optJSONArray("models")
Provider(
id = o.optString("id", UUID.randomUUID().toString()),
name = o.optString("name", "默认"),
baseURL = o.optString("baseURL", "https://api.openai.com/v1"),
model = o.optString("model", ""),
models = if (modelsArr == null) emptyList()
else (0 until modelsArr.length()).map { modelsArr.optString(it)},
videoModel = if (o.isNull("videoModel")) null else o.optString("videoModel").ifEmpty { null},
imageModel = if (o.isNull("imageModel")) null else o.optString("imageModel").ifEmpty { null},
customHeaders = o.optString("customHeaders", "")
)
}
} catch (e: Exception) {
emptyList()
}

fun addProvider(name: String, baseURL: String, key: String, headers: String = "", model: String = ""): Provider {
val p = Provider(
name = name.ifEmpty { "服务商 ${providers.size + 1}"},
baseURL = baseURL.ifEmpty { "https://api.openai.com/v1"},
model = model,
customHeaders = headers
)
providers = providers + p
setKey(key, p)
persistProviders()
setActive(p.id)
return p
}

fun updateProvider(p: Provider, name: String, baseURL: String, key: String, headers: String = "") {
providers = providers.map {
if (it.id == p.id) it.copy(
name = name.ifEmpty { it.name},
baseURL = baseURL.ifEmpty { it.baseURL},
customHeaders = headers
) else it
}
providers.firstOrNull { it.id == p.id}?.let { setKey(key, it)}
persistProviders()
}

fun deleteProvider(p: Provider) {
if (providers.size <= 1) return
setKey("", p)
providers = providers.filter { it.id!= p.id}
if (activeID == p.id) setActive(providers.first().id)
if (videoProviderID == p.id) setVideoProvider(null)
if (imageProviderID == p.id) setImageProvider(null)
persistProviders()
}

fun updateActive(transform: (Provider) -> Provider) {
providers = providers.map { if (it.id == active.id) transform(it) else it}
persistProviders()
}

fun setVideoModel(v: String, p: Provider) {
providers = providers.map { if (it.id == p.id) it.copy(videoModel = v) else it}
persistProviders()
}

fun setImageModel(v: String, p: Provider) {
providers = providers.map { if (it.id == p.id) it.copy(imageModel = v) else it}
persistProviders()
}

// 对话
fun newConversation(preset: AssistantPreset? = null): Conversation {
conversations.firstOrNull()?.let {
if (it.messages.isEmpty()) {
if (preset!= null) {
it.presetName = preset.name
it.presetPrompt = preset.prompt
it.title = preset.name
touchConversations()
}
return it
}
}
val c = Conversation(
title = preset?.name?: "新对话",
presetName = preset?.name,
presetPrompt = preset?.prompt
)
conversations = listOf(c) + conversations
saveConversations()
return c
}

fun conversation(id: String): Conversation? = conversations.firstOrNull { it.id == id}

fun touchConversations() {
conversations = conversations.toList()
saveConversations()
}

fun renameConversation(id: String, title: String) {
val t = title.trimmed()
if (t.isEmpty()) return
conversation(id)?.title = t
touchConversations()
}

fun deleteConversation(id: String) {
conversations = conversations.filter { it.id!= id}
saveConversations()
}

fun deleteAllConversations() {
conversations = emptyList()
saveConversations()
}

private fun loadConversations(): List<Conversation> = try {
if (!convFile.exists()) emptyList()
else {
val arr = JSONArray(convFile.readText())
(0 until arr.length()).map { i ->
val o = arr.getJSONObject(i)
val msgs = o.optJSONArray("messages")?: JSONArray()
Conversation(
id = o.optString("id", UUID.randomUUID().toString()),
title = o.optString("title", "新对话"),
messages = (0 until msgs.length()).map { j -> parseMessage(msgs.getJSONObject(j))}
.toMutableList(),
updated = o.optLong("updated", System.currentTimeMillis()),
presetName = if (o.isNull("presetName")) null else o.optString("presetName").ifEmpty { null},
presetPrompt = if (o.isNull("presetPrompt")) null else o.optString("presetPrompt").ifEmpty { null}
)
}
}
} catch (e: Exception) {
emptyList()
}

private fun parseMessage(o: JSONObject): ChatMessage {
val atts = o.optJSONArray("attachments")
val imgs = o.optJSONArray("images")
return ChatMessage(
id = o.optString("id", UUID.randomUUID().toString()),
role = o.optString("role", "user"),
content = o.optString("content", ""),
reasoning = if (o.isNull("reasoning")) null else o.optString("reasoning").ifEmpty { null},
images = if (imgs == null) null else (0 until imgs.length()).map { imgs.optString(it)},
attachments = if (atts == null) null else (0 until atts.length()).map { k ->
val a = atts.getJSONObject(k)
val frames = a.optJSONArray("frames")
Attachment(
id = a.optString("id", UUID.randomUUID().toString()),
name = a.optString("name", ""),
kind = a.optString("kind", "file"),
text = if (a.isNull("text")) null else a.optString("text").ifEmpty { null},
frames = if (frames == null) null else (0 until frames.length()).map { frames.optString(it)},
note = if (a.isNull("note")) null else a.optString("note").ifEmpty { null},
videoFile = if (a.isNull("videoFile")) null else a.optString("videoFile").ifEmpty { null}
)
},
videoFile = if (o.isNull("videoFile")) null else o.optString("videoFile").ifEmpty { null},
toolSteps = o.optJSONArray("toolSteps")?.let { arr -> (0 until arr.length()).map { arr.optString(it) } },
date = o.optLong("date", System.currentTimeMillis())
)
}

fun saveConversations() {
val snapshot = conversations
Thread {
try {
val arr = JSONArray()
for (c in snapshot) {
val msgs = JSONArray()
for (m in c.messages) {
val mo = JSONObject()
.put("id", m.id).put("role", m.role).put("content", m.content)
.put("reasoning", m.reasoning?: JSONObject.NULL)
.put("videoFile", m.videoFile?: JSONObject.NULL)
.put("date", m.date)
m.toolSteps?.let { mo.put("toolSteps", JSONArray(it))}
m.images?.let { mo.put("images", JSONArray(it))}
m.attachments?.let { list ->
val aa = JSONArray()
for (a in list) {
val ao = JSONObject()
.put("id", a.id).put("name", a.name).put("kind", a.kind)
.put("text", a.text?: JSONObject.NULL)
.put("note", a.note?: JSONObject.NULL)
.put("videoFile", a.videoFile?: JSONObject.NULL)
a.frames?.let { ao.put("frames", JSONArray(it))}
aa.put(ao)
}
mo.put("attachments", aa)
}
msgs.put(mo)
}
arr.put(
JSONObject().put("id", c.id).put("title", c.title)
.put("updated", c.updated).put("messages", msgs)
.put("presetName", c.presetName?: JSONObject.NULL)
.put("presetPrompt", c.presetPrompt?: JSONObject.NULL)
)
}
val tmp = File(ctx.filesDir, "conversations.json.tmp")
tmp.writeText(arr.toString())
tmp.renameTo(convFile)
} catch (e: Exception) {
// 保存失败不打扰用户
}
}.start()
}
}

// MARK: - API

class APIError(val msg: String, val status: Int? = null) : Exception(msg) {
    val friendly: String
        get() {
            val m = msg
            val low = m.lowercase()
            if (low.contains("insufficient") || low.contains("balance") || low.contains("quota")) {
                return "这家余额或额度不够了。去后台充钱，或者换一套 sk。\n（$m）"
            }
            if (status != null) {
                return when (status) {
                    401, 403 -> "sk 不对或者没权限。检查一下 sk 有没有复制全、接口地址是不是这家的。\n（$m）"
                    402 -> "余额不足或没开通。去这家后台充点钱，或者换一套 sk。\n（$m）"
                    404 -> "找不到这个接口或模型。多半是接口地址或模型名写错了。\n（$m）"
                    408 -> "等太久没回音。可能是网络慢，或者这个模型排队。\n（$m）"
                    413 -> "发的东西太大了（文件太长或图片太多）。拆小一点再发。\n（$m）"
                    429 -> "请求太频繁或额度用完了。等一会儿再发，或者去后台看额度。\n（$m）"
                    in 500..599 -> "这家服务器自己出问题了，不是你的错。等会儿再试，或者换一套 sk。\n（$m）"
                    else -> "接口拒绝了（HTTP $status）：$m"
                }
            }
            if (low.contains("insufficient") || low.contains("balance") || low.contains("quota")) {
                return "余额或额度不够了。去这家后台充钱，或者换一套 sk。\n（$m）"
            }
            if (low.contains("invalid api key") || low.contains("incorrect api key") || low.contains("unauthorized")) {
                return "sk 不对。检查有没有复制全、是不是这家的 key。\n（$m）"
            }
            if (low.contains("model") && (low.contains("not found") || low.contains("does not exist") || low.contains("invalid"))) {
                return "模型名不对。这个 sk 下面没有这个模型，点“获取模型列表”选一个。\n（$m）"
            }
            if (low.contains("context") || low.contains("maximum length") || low.contains("too long")) {
                return "对话太长，超过这个模型的上下文了。开个新对话，或者删掉前面几条。\n（$m）"
            }
            return m
        }
}

fun friendlyError(e: Throwable): String = when (e) {
    is APIError -> e.friendly
    is SocketTimeoutException -> "等太久没回音。可能是网络慢，或者这个模型排队。\n（${e.message}）"
    is UnknownHostException ->
        "连不上服务器。常见原因：代理软件把这个地址掐了，或者没网。关掉代理、或者把这个域名设成直连，再试一次。\n（${e.message}）"
    is SSLException -> "安全连接失败，接口地址可能不对，或者代理在中间拦。\n（${e.message}）"
    is java.io.IOException ->
        "连不上服务器，连接半路断了。常见原因：代理软件把这个地址掐了。关掉代理、或者把这个域名设成直连，再试一次。也可能是临时地址已经断了。\n（${e.message}）"
    else -> e.message ?: "出错了"
}

sealed class StreamEvent {
    data class Content(val s: String) : StreamEvent()
    data class Reasoning(val s: String) : StreamEvent()
    data class Usage(val prompt: Int, val completion: Int) : StreamEvent()
    data class Finish(val reason: String) : StreamEvent()
    data class ToolCalls(val calls: List<ToolCall>) : StreamEvent()
}

class APIClient(val baseURL: String, val apiKey: String, val customHeaders: String = "",
                val learnedResponsesOnlyInit: Boolean = false,
                val onResponsesOnly: (() -> Unit)? = null,
                val onKeySuccess: ((String) -> Unit)? = null) {

    companion object {
        // 本次运行里学到的「只支持 Responses 接口」的地址，学到一次就记住
        private val responsesOnlyBases = java.util.Collections.synchronizedSet(mutableSetOf<String>())

        // 普通聊天接口被拒、且拒绝理由明确指向 Responses 接口：切过去重试。
        // 普通 404（地址/模型写错）不算，必须有明确文案，免得误切。
        fun isResponsesOnly(e: Throwable): Boolean {
            if (e !is APIError) return false
            if (e.status != null && e.status !in listOf(400, 404, 405, 422)) return false
            val low = e.msg.lowercase()
            val phrases = listOf("only supports the responses", "only supported in the responses",
                "only supported via the responses", "only accessible via the /responses",
                "not accessible via the /chat/completions",
                "not supported via the /chat/completions",
                "wire_api", "只支持 responses", "只支持responses",
                "不支持 chat completions", "不支持chat completions")
            if (phrases.any { low.contains(it) }) return true
            return low.contains("unsupported_endpoint") && low.contains("responses")
        }

        // 多把 sk：一行一把，或逗号/分号分隔；旧数据只有一把时就是它自己
        fun parseKeys(raw: String): List<String> =
            raw.split('\n', ',', '，', ';', '；')
                .map { it.trimmed() }
                .filter { it.isNotEmpty() }
                .distinct()

        fun normalize(raw: String): String {
            var s = raw.trimmed()
            while (s.endsWith("/")) s = s.dropLast(1)
            for (suffix in listOf("/chat/completions", "/responses", "/models")) {
                if (s.endsWith(suffix)) s = s.dropLast(suffix.length)
            }
            while (s.endsWith("/")) s = s.dropLast(1)
            if (!s.lowercase().startsWith("http")) s = "https://$s"
            try {
                val u = URL(s)
                if (u.path.isEmpty() || u.path == "/") s += "/v1"
            } catch (e: Exception) {
                // 地址格式不对时交给请求时报错
            }
            return s
        }

        fun errorText(data: ByteArray): String {
            val text = String(data, Charsets.UTF_8)
            try {
                val obj = JSONObject(text)
                obj.optJSONObject("error")?.let { e ->
                    val m = e.optString("message")
                    if (m.isNotEmpty()) {
                        // 带上错误码（如 unsupported_endpoint），自动识别接口类型时要用
                        val code = e.optString("code")
                        return if (code.isNotEmpty() && !m.contains(code)) "$m ($code)" else m
                    }
                }
                obj.optString("message").takeIf { it.isNotEmpty() }?.let { return it }
                obj.optString("error").takeIf { it.isNotEmpty() }?.let { return it }
                obj.optString("msg").takeIf { it.isNotEmpty() }?.let { return it }
            } catch (e: Exception) {
                // 不是 JSON 就返回原文
            }
            val s = text.take(600)
            return s.ifEmpty { "没有返回内容" }
        }
    }

    private val keys: List<String> = parseKeys(apiKey).ifEmpty { listOf("") }
    // 本次运行里成功过的钥匙排最前（生视频建任务和查进度要用同一把）
    @Volatile private var preferredKey: String? = null
    val learnedResponsesOnly: Boolean
        get() = learnedResponsesOnlyInit || responsesOnlyBases.contains(normalize(baseURL))
    fun markResponsesOnly() {
        responsesOnlyBases.add(normalize(baseURL))
        onResponsesOnly?.invoke()
    }
    private fun effectiveKeys(): List<String> {
        val pk = preferredKey
        return if (pk != null && keys.contains(pk)) listOf(pk) + keys.filter { it != pk } else keys
    }
    private fun markSuccess(key: String) {
        if (key.isNotEmpty()) {
            preferredKey = key
            onKeySuccess?.invoke(key)
        }
    }

    // 换一把 sk 还可能成的错误：钥匙不对/没权限/余额不足/太频繁/服务器忙
    private fun retryable(e: Throwable): Boolean {
        if (e !is APIError) return false
        if (e.status in listOf(401, 402, 403, 429) || (e.status ?: 0) in 500..599) return true
        val m = e.msg.lowercase()
        return listOf("insufficient", "balance", "quota", "invalid api key",
            "incorrect api key", "unauthorized", "余额", "额度").any { m.contains(it) }
    }

    private fun open(path: String, method: String, key: String = preferredKey ?: keys.firstOrNull() ?: ""): HttpURLConnection {
        val url = try {
            URL(normalize(baseURL) + path)
        } catch (e: Exception) {
            throw APIError("接口地址格式不对")
        }
        val conn = url.openConnection() as HttpURLConnection
        conn.requestMethod = method
        conn.setRequestProperty("Authorization", "Bearer ${key.trimmed()}")
        conn.setRequestProperty("Content-Type", "application/json")
        // 有些中转套了 Cloudflare，默认 UA 会被当机器人拦（403 error code: 1010），报个正常名字
        conn.setRequestProperty("User-Agent", "JiJianAI (Android)")
        // 自定义请求头：每行「名字: 值」，Authorization 和 Content-Type 不让覆盖，免得把轮换弄坏
        for (line in customHeaders.lines()) {
            val idx = line.indexOf(':')
            if (idx <= 0) continue
            val name = line.substring(0, idx).trimmed()
            val value = line.substring(idx + 1).trimmed()
            if (name.isEmpty() || value.isEmpty()) continue
            if (name.equals("Authorization", true) || name.equals("Content-Type", true)) continue
            conn.setRequestProperty(name, value)
        }
        conn.connectTimeout = 30_000
        conn.readTimeout = 120_000
        if (method == "POST") conn.doOutput = true
        return conn
    }

    private fun readAll(conn: HttpURLConnection): ByteArray {
        val stream = if (conn.responseCode in 200..299) conn.inputStream else conn.errorStream
        return stream?.readBytes() ?: ByteArray(0)
    }

    suspend fun listModels(): List<String> {
        var last: Exception? = null
        for ((i, key) in effectiveKeys().withIndex()) {
            try {
                val r = listModelsOnce(key)
                markSuccess(key)
                return r
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                last = e
                if (!retryable(e) || i == keys.size - 1) throw e
            }
        }
        throw last ?: APIError("获取模型列表失败")
    }

    private suspend fun listModelsOnce(key: String): List<String> = withContext(Dispatchers.IO) {
        val conn = open("/models", "GET", key)
        try {
            val data = readAll(conn)
            if (conn.responseCode !in 200..299) throw APIError(errorText(data), conn.responseCode)
            val arr = JSONObject(String(data, Charsets.UTF_8)).optJSONArray("data")
                ?: throw APIError("模型列表格式看不懂：" + errorText(data))
            (0 until arr.length()).mapNotNull {
                arr.optJSONObject(it)?.optString("id")?.takeIf { id -> id.isNotEmpty() }
            }.sorted()
        } finally {
            conn.disconnect()
        }
    }

    /** 流式聊天；onEvent 在 IO 线程回调，调用方自己切回主线程刷界面。
        多把 sk 时按顺序试，还没开始出字就失败（钥匙/余额/限流/服务器忙）自动换下一把。 */
    suspend fun stream(
        model: String,
        messages: JSONArray,
        reasoningEffort: String = "auto",
        tools: JSONArray? = null,
        onEvent: (StreamEvent) -> Unit
    ) {
        var last: Exception? = null
        for ((i, key) in effectiveKeys().withIndex()) {
            var emitted = false
            val emit: (StreamEvent) -> Unit = { ev ->
                if (ev is StreamEvent.Content || ev is StreamEvent.Reasoning || ev is StreamEvent.ToolCalls) {
                    emitted = true
                }
                onEvent(ev)
            }
            try {
                if (learnedResponsesOnly) {
                    streamResponsesOnce(key, model, messages, reasoningEffort, tools, emit)
                } else {
                    try {
                        streamOnce(key, model, messages, reasoningEffort, tools, emit)
                    } catch (e: Exception) {
                        // 只支持 Responses 接口的中转：自动切过去并记住，以后直达
                        if (emitted || !isResponsesOnly(e)) throw e
                        markResponsesOnly()
                        streamResponsesOnce(key, model, messages, reasoningEffort, tools, emit)
                    }
                }
                markSuccess(key)
                return
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                last = e
                if (emitted || !retryable(e) || i == keys.size - 1) throw e
            }
        }
        throw last ?: APIError("请求失败")
    }


    // 把普通聊天格式的消息翻成 Responses 接口的 input：系统提示进 instructions，
    // 图片换 input_image，工具调用/结果换 function_call / function_call_output
    private fun responsesInput(messages: JSONArray, stripImages: Boolean): Pair<String, JSONArray> {
        fun textOf(content: Any?): String? = when (content) {
            is String -> content
            is JSONArray -> (0 until content.length()).mapNotNull {
                content.optJSONObject(it)?.optString("text")?.takeIf { t -> t.isNotEmpty() }
            }.joinToString("\n").takeIf { it.isNotEmpty() }
            else -> null
        }
        val instructions = mutableListOf<String>()
        val input = JSONArray()
        for (i in 0 until messages.length()) {
            val m = messages.optJSONObject(i) ?: continue
            when (val role = m.optString("role", "user")) {
                "system", "developer" ->
                    textOf(m.opt("content"))?.takeIf { it.isNotEmpty() }?.let { instructions.add(it) }
                "tool" -> input.put(JSONObject()
                    .put("type", "function_call_output")
                    .put("call_id", m.optString("tool_call_id"))
                    .put("output", textOf(m.opt("content")) ?: ""))
                "assistant" -> {
                    textOf(m.opt("content"))?.takeIf { it.isNotEmpty() }?.let { t ->
                        input.put(JSONObject().put("role", "assistant").put("content",
                            JSONArray().put(JSONObject().put("type", "output_text").put("text", t))))
                    }
                    m.optJSONArray("tool_calls")?.let { tcs ->
                        for (j in 0 until tcs.length()) {
                            val tc = tcs.optJSONObject(j) ?: continue
                            val fn = tc.optJSONObject("function")
                            input.put(JSONObject()
                                .put("type", "function_call")
                                .put("call_id", tc.optString("id"))
                                .put("name", fn?.optString("name") ?: "")
                                .put("arguments", fn?.optString("arguments")?.ifEmpty { "{}" } ?: "{}"))
                        }
                    }
                }
                else -> {
                    val parts = JSONArray()
                    val content = m.opt("content")
                    if (content is String) {
                        if (content.isNotEmpty()) {
                            parts.put(JSONObject().put("type", "input_text").put("text", content))
                        }
                    } else if (content is JSONArray) {
                        for (j in 0 until content.length()) {
                            val part = content.optJSONObject(j) ?: continue
                            when (part.optString("type")) {
                                "text", "input_text" -> part.optString("text")
                                    .takeIf { it.isNotEmpty() }?.let { t ->
                                        parts.put(JSONObject().put("type", "input_text").put("text", t))
                                    }
                                "image_url", "input_image" -> {
                                    if (stripImages) {
                                        parts.put(JSONObject().put("type", "input_text")
                                            .put("text", "（这里原本有一张图片，这家接口暂时不让发图片，已省略）"))
                                    } else {
                                        val url = part.optJSONObject("image_url")?.optString("url")
                                            ?.takeIf { it.isNotEmpty() } ?: part.optString("image_url")
                                        if (url.isNotEmpty()) {
                                            parts.put(JSONObject().put("type", "input_image")
                                                .put("image_url", url))
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if (parts.length() > 0) {
                        input.put(JSONObject().put("role", role).put("content", parts))
                    }
                }
            }
        }
        return instructions.joinToString("\n\n") to input
    }

    // 工具定义翻成 Responses 格式（拍平 function 层；strict 关掉，免得可选参数被拒）
    private fun responsesTools(tools: JSONArray): JSONArray {
        val out = JSONArray()
        for (i in 0 until tools.length()) {
            val fn = tools.optJSONObject(i)?.optJSONObject("function") ?: continue
            val name = fn.optString("name")
            if (name.isEmpty()) continue
            val t = JSONObject().put("type", "function").put("name", name).put("strict", false)
            fn.opt("description")?.let { t.put("description", it) }
            fn.opt("parameters")?.let { t.put("parameters", it) }
            out.put(t)
        }
        return out
    }

    private fun messagesHaveImages(messages: JSONArray): Boolean {
        for (i in 0 until messages.length()) {
            val arr = messages.optJSONObject(i)?.optJSONArray("content") ?: continue
            for (j in 0 until arr.length()) {
                val t = arr.optJSONObject(j)?.optString("type") ?: ""
                if (t == "image_url" || t == "input_image") return true
            }
        }
        return false
    }

    // Responses 接口（/responses）流式聊天。有些中转只认这种接口且必须流式。
    private suspend fun streamResponsesOnce(
        key: String,
        model: String,
        messages: JSONArray,
        reasoningEffort: String = "auto",
        tools: JSONArray? = null,
        onEvent: (StreamEvent) -> Unit
    ) {
        var stripImages = false
        var attempt = 0
        while (true) {
            attempt += 1
            var emitted = false
            try {
                withContext(Dispatchers.IO) {
                    val (instructions, input) = responsesInput(messages, stripImages)
                    val body = JSONObject()
                        .put("model", model)
                        .put("input", input)
                        .put("stream", true)
                        .put("store", false)
                    if (instructions.isNotEmpty()) body.put("instructions", instructions)
                    if (tools != null && tools.length() > 0) {
                        body.put("tools", responsesTools(tools))
                        body.put("tool_choice", "auto")
                        body.put("parallel_tool_calls", true)
                    }
                    when (reasoningEffort) {
                        "none" -> body.put("reasoning", JSONObject().put("effort", "none"))
                        "low", "medium", "high" -> body.put("reasoning",
                            JSONObject().put("effort", reasoningEffort).put("summary", "auto"))
                        "max" -> body.put("reasoning",
                            JSONObject().put("effort", "high").put("summary", "auto"))
                    }
                    val conn = open("/responses", "POST", key)
                    conn.setRequestProperty("Accept", "text/event-stream")
                    try {
                        conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
                        if (conn.responseCode !in 200..299) {
                            throw APIError(errorText(readAll(conn)), conn.responseCode)
                        }
                        var gotAny = false
                        var yieldedContent = false
                        val raw = StringBuilder()
                        val toolAcc = linkedMapOf<String, ToolCall>()
                        fun upsertTool(itemID: String, callID: String, name: String, arguments: String?) {
                            val cur = toolAcc.getOrPut(itemID) { ToolCall("", "", "") }
                            if (callID.isNotEmpty()) cur.id = callID
                            if (name.isNotEmpty()) cur.name = name
                            if (arguments != null) cur.arguments = arguments
                        }
                        BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { reader ->
                            while (true) {
                                val line = reader.readLine() ?: break
                                val t = line.trim()
                                if (!t.startsWith("data:")) {
                                    if (t.isNotEmpty() && raw.length < 200_000) raw.append(t).append('\n')
                                    continue
                                }
                                val payload = t.drop(5).trim()
                                if (payload == "[DONE]") break
                                val obj = try {
                                    JSONObject(payload)
                                } catch (e: Exception) {
                                    continue
                                }
                                when (obj.optString("type")) {
                                    "response.output_text.delta" -> {
                                        val d = obj.optString("delta")
                                        if (d.isNotEmpty()) {
                                            gotAny = true; emitted = true; yieldedContent = true
                                            onEvent(StreamEvent.Content(d))
                                        }
                                    }
                                    "response.reasoning_summary_text.delta",
                                    "response.reasoning_text.delta" -> {
                                        val d = obj.optString("delta")
                                        if (d.isNotEmpty()) {
                                            gotAny = true; emitted = true
                                            onEvent(StreamEvent.Reasoning(d))
                                        }
                                    }
                                    "response.output_item.added", "response.output_item.done" -> {
                                        val item = obj.optJSONObject("item")
                                        if (item != null && item.optString("type") == "function_call") {
                                            val itemID = item.optString("id")
                                                .ifEmpty { item.optString("call_id") }
                                                .ifEmpty { java.util.UUID.randomUUID().toString() }
                                            upsertTool(itemID, item.optString("call_id"),
                                                item.optString("name"),
                                                if (item.has("arguments")) item.optString("arguments") else null)
                                            gotAny = true; emitted = true
                                        } else if (item != null && item.optString("type") == "message"
                                            && !yieldedContent) {
                                            // 个别中转只给最终整段、不发 delta
                                            val parts = item.optJSONArray("content")
                                            val text = StringBuilder()
                                            if (parts != null) {
                                                for (j in 0 until parts.length()) {
                                                    val part = parts.optJSONObject(j) ?: continue
                                                    if (part.optString("type") == "output_text") {
                                                        text.append(part.optString("text"))
                                                    }
                                                }
                                            }
                                            if (text.isNotEmpty()) {
                                                gotAny = true; emitted = true; yieldedContent = true
                                                onEvent(StreamEvent.Content(text.toString()))
                                            }
                                        }
                                    }
                                    "response.function_call_arguments.delta" -> {
                                        val itemID = obj.optString("item_id")
                                        val d = obj.optString("delta")
                                        if (itemID.isNotEmpty() && d.isNotEmpty()) {
                                            val cur = toolAcc.getOrPut(itemID) { ToolCall("", "", "") }
                                            cur.arguments += d
                                            gotAny = true; emitted = true
                                        }
                                    }
                                    "response.function_call_arguments.done" -> {
                                        val itemID = obj.optString("item_id")
                                        if (itemID.isNotEmpty() && obj.has("arguments")) {
                                            upsertTool(itemID, "", "", obj.optString("arguments"))
                                        }
                                    }
                                    "response.completed", "response.incomplete" -> {
                                        val respObj = obj.optJSONObject("response")
                                        respObj?.optJSONObject("usage")?.let { u ->
                                            val pt = u.optInt("input_tokens", 0)
                                            val ct = u.optInt("output_tokens", 0)
                                            if (pt > 0 || ct > 0) onEvent(StreamEvent.Usage(pt, ct))
                                        }
                                        if (obj.optString("type") == "response.incomplete") {
                                            val reason = respObj?.optJSONObject("incomplete_details")
                                                ?.optString("reason")?.ifEmpty { "length" } ?: "length"
                                            onEvent(StreamEvent.Finish(reason))
                                        } else {
                                            onEvent(StreamEvent.Finish(
                                                if (toolAcc.isEmpty()) "stop" else "tool_calls"))
                                        }
                                    }
                                    "response.failed", "error" ->
                                        throw APIError(errorText(payload.toByteArray(Charsets.UTF_8)))
                                }
                            }
                        }
                        // 个别中转不流式、直接返回整段 JSON
                        if (!gotAny) {
                            val rawText = raw.toString()
                            val obj = try {
                                JSONObject(rawText)
                            } catch (e: Exception) {
                                null
                            }
                            val output = obj?.optJSONArray("output")
                            if (obj != null && output != null) {
                                for (j in 0 until output.length()) {
                                    val item = output.optJSONObject(j) ?: continue
                                    when (item.optString("type")) {
                                        "message" -> {
                                            val parts = item.optJSONArray("content")
                                            val text = StringBuilder()
                                            if (parts != null) {
                                                for (k in 0 until parts.length()) {
                                                    val part = parts.optJSONObject(k) ?: continue
                                                    if (part.optString("type") == "output_text") {
                                                        text.append(part.optString("text"))
                                                    }
                                                }
                                            }
                                            if (text.isNotEmpty()) {
                                                emitted = true
                                                onEvent(StreamEvent.Content(text.toString()))
                                            }
                                        }
                                        "function_call" -> {
                                            val itemID = item.optString("id")
                                                .ifEmpty { item.optString("call_id") }
                                                .ifEmpty { java.util.UUID.randomUUID().toString() }
                                            upsertTool(itemID, item.optString("call_id"),
                                                item.optString("name"),
                                                if (item.has("arguments")) item.optString("arguments") else null)
                                            emitted = true
                                        }
                                    }
                                }
                                obj.optJSONObject("usage")?.let { u ->
                                    onEvent(StreamEvent.Usage(u.optInt("input_tokens", 0),
                                        u.optInt("output_tokens", 0)))
                                }
                            } else if (rawText.isNotEmpty()) {
                                throw APIError(errorText(rawText.toByteArray(Charsets.UTF_8)))
                            } else {
                                throw APIError("接口没有返回任何内容，检查一下模型名对不对")
                            }
                        }
                        val calls = toolAcc.values.filter { it.name.isNotEmpty() }
                        if (calls.isNotEmpty()) onEvent(StreamEvent.ToolCalls(calls))
                    } finally {
                        conn.disconnect()
                    }
                }
                return
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                // 这家暂时不让发图片：去掉图片重试一次，免得带图历史卡死整个对话
                val msg = (e as? APIError)?.msg ?: ""
                if (attempt < 2 && !emitted && !stripImages && messagesHaveImages(messages)
                    && (msg.contains("图片") || msg.lowercase().contains("image"))) {
                    stripImages = true
                    continue
                }
                throw e
            }
        }
    }

    // 只支持 Responses 接口的中转：用流式接口把回复文字收齐（生图走聊天通道时用）
    suspend fun responsesText(model: String, messages: JSONArray): String {
        val out = StringBuilder()
        stream(model, messages, "auto", null) { ev ->
            if (ev is StreamEvent.Content) out.append(ev.s)
        }
        return out.toString()
    }

    private suspend fun streamOnce(
        key: String,
        model: String,
        messages: JSONArray,
        reasoningEffort: String = "auto",
        tools: JSONArray? = null,
        onEvent: (StreamEvent) -> Unit
    ) = withContext(Dispatchers.IO) {
        val body = JSONObject()
            .put("model", model)
            .put("messages", messages)
            .put("stream", true)
            .put("stream_options", JSONObject().put("include_usage", true))
        if (tools != null) {
            body.put("tools", tools)
            body.put("tool_choice", "auto")
        }
        when (reasoningEffort) {
            "none" -> {
                body.put("reasoning_effort", "none")
                body.put("enable_thinking", false)
                body.put("thinking", JSONObject().put("type", "disabled"))
            }
            "low", "medium", "high" -> {
                body.put("reasoning_effort", reasoningEffort)
                body.put("enable_thinking", true)
            }
            "max" -> {
                body.put("reasoning_effort", "high")
                body.put("enable_thinking", true)
                body.put("thinking", JSONObject().put("type", "enabled").put("budget_tokens", 32768))
            }
        }
        val conn = open("/chat/completions", "POST", key)
        conn.setRequestProperty("Accept", "text/event-stream")
        try {
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            if (conn.responseCode !in 200..299) {
                val data = readAll(conn)
                throw APIError(errorText(data), conn.responseCode)
            }
            var gotAny = false
            val raw = StringBuilder()
            val toolAcc = mutableMapOf<Int, ToolCall>()
            BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { reader ->
                while (true) {
                    val line = reader.readLine() ?: break
                    val t = line.trim()
                    if (!t.startsWith("data:")) {
                        if (t.isNotEmpty() && raw.length < 200_000) raw.append(t).append('\n')
                        continue
                    }
                    val payload = t.drop(5).trim()
                    if (payload == "[DONE]") break
                    val obj = try {
                        JSONObject(payload)
                    } catch (e: Exception) {
                        continue
                    }
                    if (obj.has("error") && !obj.isNull("error")) {
                        throw APIError(errorText(payload.toByteArray(Charsets.UTF_8)))
                    }
                    obj.optJSONObject("usage")?.let { u ->
                        val pt = u.optInt("prompt_tokens", 0)
                        val ct = u.optInt("completion_tokens", 0)
                        if (pt > 0 || ct > 0) onEvent(StreamEvent.Usage(pt, ct))
                    }
                    val first = obj.optJSONArray("choices")?.optJSONObject(0) ?: continue
                    first.optString("finish_reason").takeIf { it.isNotEmpty() }?.let {
                        onEvent(StreamEvent.Finish(it))
                    }
                    val delta = first.optJSONObject("delta") ?: first.optJSONObject("message") ?: JSONObject()
                    val rc = delta.optString("reasoning_content").ifEmpty { delta.optString("reasoning") }
                    if (rc.isNotEmpty()) {
                        gotAny = true
                        onEvent(StreamEvent.Reasoning(rc))
                    }
                    val c = delta.optString("content")
                    if (c.isNotEmpty()) {
                        gotAny = true
                        onEvent(StreamEvent.Content(c))
                    }
                    delta.optJSONArray("tool_calls")?.let { tcs ->
                        for (j in 0 until tcs.length()) {
                            val tc = tcs.optJSONObject(j) ?: continue
                            val idx = if (tc.has("index")) tc.optInt("index") else toolAcc.size
                            val cur = toolAcc.getOrPut(idx) { ToolCall("", "", "") }
                            tc.optString("id").takeIf { it.isNotEmpty() }?.let { cur.id = it }
                            tc.optJSONObject("function")?.let { fn ->
                                cur.name += fn.optString("name")
                                cur.arguments += fn.optString("arguments")
                            }
                            gotAny = true
                        }
                    }
                }
            }
            // 有些中转不支持流式，直接返回整段 JSON
            if (!gotAny) {
                val rawText = raw.toString()
                val obj = try {
                    JSONObject(rawText)
                } catch (e: Exception) {
                    null
                }
                val msg = obj?.optJSONArray("choices")?.optJSONObject(0)?.optJSONObject("message")
                if (obj != null && msg != null) {
                    msg.optString("reasoning_content").takeIf { it.isNotEmpty() }
                        ?.let { onEvent(StreamEvent.Reasoning(it)) }
                    msg.optString("content").takeIf { it.isNotEmpty() }
                        ?.let { onEvent(StreamEvent.Content(it)) }
                    msg.optJSONArray("tool_calls")?.let { tcs ->
                        for (j in 0 until tcs.length()) {
                            val tc = tcs.optJSONObject(j) ?: continue
                            val fn = tc.optJSONObject("function")
                            toolAcc[j] = ToolCall(tc.optString("id"),
                                fn?.optString("name") ?: "", fn?.optString("arguments") ?: "")
                        }
                    }
                    obj.optJSONObject("usage")?.let { u ->
                        onEvent(StreamEvent.Usage(u.optInt("prompt_tokens", 0), u.optInt("completion_tokens", 0)))
                    }
                    obj.optJSONArray("choices")?.optJSONObject(0)?.optString("finish_reason")
                        ?.takeIf { it.isNotEmpty() }?.let { onEvent(StreamEvent.Finish(it)) }
                } else if (rawText.isNotEmpty()) {
                    throw APIError(errorText(rawText.toByteArray(Charsets.UTF_8)))
                } else {
                    throw APIError("接口没有返回任何内容，检查一下模型名对不对")
                }
            }
            val calls = toolAcc.keys.sorted().map { toolAcc[it]!! }.filter { it.name.isNotEmpty() }
            if (calls.isNotEmpty()) onEvent(StreamEvent.ToolCalls(calls))
        } finally {
            conn.disconnect()
        }
    }

    // 生视频
    private suspend fun jsonRequest(path: String, method: String, body: JSONObject? = null): JSONObject {
        var last: Exception? = null
        for ((i, key) in effectiveKeys().withIndex()) {
            try {
                val r = jsonRequestOnce(key, path, method, body)
                markSuccess(key)
                return r
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                last = e
                if (!retryable(e) || i == keys.size - 1) throw e
            }
        }
        throw last ?: APIError("请求失败")
    }

    private suspend fun jsonRequestOnce(key: String, path: String, method: String, body: JSONObject? = null): JSONObject =
        withContext(Dispatchers.IO) {
            val conn = open(path, method, key)
            try {
                if (body != null) {
                    conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
                }
                val data = readAll(conn)
                if (conn.responseCode !in 200..299) throw APIError(errorText(data), conn.responseCode)
                val obj = try {
                    JSONObject(String(data, Charsets.UTF_8))
                } catch (e: Exception) {
                    throw APIError("返回格式看不懂：" + errorText(data))
                }
                if (obj.has("error") && !obj.isNull("error")) throw APIError(errorText(data))
                obj
            } finally {
                conn.disconnect()
            }
        }

    private fun parseJob(obj: JSONObject): VideoJob {
        val inner = obj.optJSONObject("data") ?: obj
        var url: String? = null
        for (key in listOf("video_url", "url", "download_url", "output_url", "result_url")) {
            val v = inner.optString(key)
            if (v.startsWith("http")) {
                url = v
                break
            }
        }
        if (url == null) {
            inner.optJSONArray("data")?.optJSONObject(0)?.optString("url")
                ?.takeIf { it.startsWith("http") }?.let { url = it }
        }
        if (url == null) {
            inner.optJSONObject("output")?.optString("url")
                ?.takeIf { it.startsWith("http") }?.let { url = it }
        }
        if (url == null) {
            inner.optJSONArray("output")?.optString(0)
                ?.takeIf { it.startsWith("http") }?.let { url = it }
        }
        val id = inner.optString("id").ifEmpty { inner.optString("task_id") }.ifEmpty { obj.optString("id") }
        val status = inner.optString("status").ifEmpty { obj.optString("status") }.lowercase()
        val progress = when {
            inner.has("progress") -> inner.optInt("progress")
            obj.has("progress") -> obj.optInt("progress")
            else -> null
        }
        return VideoJob(id = id, status = status, progress = progress, url = url)
    }

    suspend fun generateImage(model: String, prompt: String, size: String): ByteArray {
        val body = JSONObject().put("model", model).put("prompt", prompt).put("n", 1)
        if (size.isNotEmpty()) body.put("size", size)
        body.put("response_format", "b64_json")
        val obj = try {
            jsonRequest("/images/generations", "POST", body)
        } catch (e: APIError) {
            if (e.status == 400 || e.status == 404 || e.status == 405 || e.status == 422) {
                body.remove("response_format")
                body.remove("size")
                try {
                    jsonRequest("/images/generations", "POST", body)
                } catch (e2: Exception) {
                    return imageViaChat(model, prompt, size)
                }
            } else {
                return imageViaChat(model, prompt, size)
            }
        }
        val first = obj.optJSONArray("data")?.optJSONObject(0)
        if (first != null) {
            val b64 = first.optString("b64_json")
            if (b64.isNotEmpty()) {
                val data = Base64.decode(b64, Base64.DEFAULT)
                if (data.size > 1000) return data
            }
            val url = first.optString("url")
            if (url.startsWith("http")) {
                val data = withContext(Dispatchers.IO) { URL(url).readBytes() }
                if (data.size > 1000) return data
            }
        }
        throw APIError("接口没返回图片，可能是这个模型不能生图，或者余额不足")
    }

    suspend fun imageViaChat(model: String, prompt: String, size: String): ByteArray {
        val body = JSONObject().put("model", model).put(
            "messages", JSONArray().put(
                JSONObject().put("role", "user")
                    .put("content", "请生成一张图片：$prompt\n规格：$size。请直接输出图片，不要只回复文字描述。")
            )
        )
        val text = try {
            val obj = jsonRequest("/chat/completions", "POST", body)
            obj.optJSONArray("choices")?.optJSONObject(0)
                ?.optJSONObject("message")?.optString("content") ?: ""
        } catch (e: Exception) {
            if (!isResponsesOnly(e)) throw e
            markResponsesOnly()
            responsesText(model, body.optJSONArray("messages") ?: JSONArray())
        }
        val b64m = Regex("data:image/[^;]+;base64,([A-Za-z0-9+/=]+)").find(text)
        if (b64m != null) {
            val data = Base64.decode(b64m.groupValues[1], Base64.DEFAULT)
            if (data.size > 1000) return data
        }
        val urlm = Regex("https?://[^\\s)\\]]+\\.(png|jpg|jpeg|webp)[^\\s)\\]]*").find(text)
        if (urlm != null) {
            val data = withContext(Dispatchers.IO) { URL(urlm.value).readBytes() }
            if (data.size > 1000) return data
        }
        throw APIError("这家接口没给你的账号开生图权限（模型列表里有，但分组没开通）。去中转站后台看看能不能开生图分组，或者换一家有生图权限的 sk。")
    }

    suspend fun createVideo(
        model: String, prompt: String, size: String, seconds: Int, imageBase64: String?
    ): VideoJob {
        val body = JSONObject().put("model", model).put("prompt", prompt)
        if (size.isNotEmpty()) body.put("size", size)
        if (seconds > 0) {
            body.put("seconds", seconds)
            body.put("duration", seconds)
        }
        if (imageBase64 != null) {
            body.put("image", "data:image/jpeg;base64,$imageBase64")
            body.put("image_url", "data:image/jpeg;base64,$imageBase64")
        }
        return try {
            parseJob(jsonRequest("/videos", "POST", body))
        } catch (e: APIError) {
            if (e.status == 404 || e.status == 405) {
                try {
                    parseJob(jsonRequest("/video/generations", "POST", body))
                } catch (e2: APIError) {
                    if (e2.status == 404 || e2.status == 405) throw APIError("没有可用的视频模型")
                    throw e2
                }
            } else throw e
        }
    }

    suspend fun videoStatus(id: String): VideoJob {
        return try {
            parseJob(jsonRequest("/videos/$id", "GET"))
        } catch (e: APIError) {
            if (e.status == 404 || e.status == 405) parseJob(jsonRequest("/video/generations/$id", "GET"))
            else throw e
        }
    }

    suspend fun downloadVideo(job: VideoJob): ByteArray = withContext(Dispatchers.IO) {
        job.url?.takeIf { it.startsWith("http") }?.let { u ->
            try {
                val conn = URL(u).openConnection() as HttpURLConnection
                conn.connectTimeout = 30_000
                conn.readTimeout = 180_000
                try {
                    if (conn.responseCode in 200..299) {
                        val data = conn.inputStream.readBytes()
                        if (data.size > 10_000) return@withContext data
                    }
                } finally {
                    conn.disconnect()
                }
            } catch (e: Exception) {
                if (e is CancellationException) throw e
            }
        }
        for (path in listOf("/videos/${job.id}/content", "/videos/${job.id}/download")) {
            try {
                val conn = open(path, "GET")
                try {
                    if (conn.responseCode in 200..299) {
                        val data = conn.inputStream.readBytes()
                        if (data.size > 10_000) return@withContext data
                    }
                } finally {
                    conn.disconnect()
                }
            } catch (e: Exception) {
                if (e is CancellationException) throw e
            }
        }
        throw APIError("视频生成好了，但下载不下来（接口没给下载地址）")
    }
}

data class VideoJob(val id: String, val status: String, val progress: Int? = null, val url: String? = null)

// 免费图源兜底：sk 生不了图时也不让用户空手——先免费生图，失败再找真实照片
object FreeImage {
private val subjects = listOf(
"小猫" to "cat", "猫" to "cat", "小狗" to "dog", "狗" to "dog", "熊猫" to "panda",
"兔子" to "rabbit", "鸟" to "bird", "鱼" to "fish", "马" to "horse", "花" to "flower",
"山" to "mountain", "海" to "ocean", "湖" to "lake", "雪" to "snow", "雨" to "rain",
"城市" to "city", "森林" to "forest", "日落" to "sunset", "星空" to "starry sky",
"月亮" to "moon", "太阳" to "sun", "汽车" to "car", "飞机" to "airplane",
"美食" to "food", "咖啡" to "coffee", "蛋糕" to "cake", "女孩" to "girl",
"男孩" to "boy", "风景" to "landscape", "建筑" to "architecture", "桥" to "bridge"
)

fun keyword(prompt: String): String {
for ((cn, en) in subjects) if (prompt.contains(cn)) return en
val words = prompt.split(Regex("[^A-Za-z0-9]+")).filter { it.length > 1 }
return if (words.isEmpty()) prompt else words.joinToString(" ")
}

private fun get(url: String, timeoutMs: Int = 60000): ByteArray? {
return try {
val conn = URL(url).openConnection() as HttpURLConnection
conn.connectTimeout = timeoutMs
conn.readTimeout = timeoutMs
conn.instanceFollowRedirects = true
conn.setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36")
if (conn.responseCode != 200) null
else conn.inputStream.readBytes().takeIf { it.size > 5000 }
} catch (e: Exception) { null }
}

private fun isImage(d: ByteArray): Boolean {
if (d.size <= 4) return false
val b0 = d[0].toInt() and 0xFF
val b1 = d[1].toInt() and 0xFF
return (b0 == 0xFF && b1 == 0xD8) || (b0 == 0x89 && b1 == 0x50) ||
(b0 == 0x47 && b1 == 0x49) || (b0 == 0x52 && b1 == 0x49)
}

fun fetch(prompt: String, size: String): ByteArray? {
val parts = size.split("x").mapNotNull { it.toIntOrNull() }
val w = parts.getOrNull(0) ?: 1024
val h = parts.getOrNull(1) ?: 1024
val seed = (1..999999).random()
val enc = URLEncoder.encode(prompt, "UTF-8").replace("+", "%20")
get("https://image.pollinations.ai/prompt/$enc?width=$w&height=$h&nologo=true&seed=$seed", 90000)
?.takeIf { isImage(it) }?.let { return it }
val kw = URLEncoder.encode(keyword(prompt), "UTF-8")
val json = get("https://api.openverse.org/v1/images/?q=$kw&page_size=5&filter_dead=false", 30000)
if (json != null) {
try {
val results = JSONObject(String(json, Charsets.UTF_8)).optJSONArray("results")
if (results != null) {
val idx = (0 until results.length()).shuffled()
for (i in idx) {
val s = results.optJSONObject(i)?.optString("url") ?: continue
get(s, 30000)?.takeIf { isImage(it) }?.let { return it }
}
}
} catch (e: Exception) { }
}
get("https://picsum.photos/$w/$h?random=$seed", 30000)?.takeIf { isImage(it) }?.let { return it }
return null
}
}

object ImageModelPicker {
val keywords = listOf(
"gpt-image", "seedream", "dall-e", "flux", "imagen", "stable-diffusion",
"sdxl", "midjourney", "ideogram", "recraft", "kolors", "cogview", "image"
)

fun pick(models: List<String>): String? {
for (kw in keywords) {
val cands = models.filter { it.lowercase().contains(kw) }
if (cands.isNotEmpty()) {
return cands.maxWithOrNull(compareBy({ versionKey(it).getOrElse(0) { 0.0 } },
{ versionKey(it).getOrElse(1) { 0.0 } }))
}
}
return null
}

fun versionKey(name: String): List<Double> =
Regex("[0-9]+(\\.[0-9]+)?").findAll(name).map { it.value.toDouble() }.toList()
}

object VideoModelPicker {
    val keywords = listOf(
        "sora", "veo", "kling", "runway", "pika", "luma", "hailuo",
        "minimax-video", "wan2", "wanx", "cogvideo", "hunyuanvideo",
        "seedance", "vidu", "video"
    )

    fun pick(models: List<String>): String? {
        for (kw in keywords) {
            models.firstOrNull { it.lowercase().contains(kw) }?.let { return it }
        }
        return null
    }
}

object VideoFiles {
    fun dir(ctx: Context): File {
        val d = File(ctx.filesDir, "videos")
        if (!d.exists()) d.mkdirs()
        return d
    }

    fun save(ctx: Context, data: ByteArray, ext: String = "mp4"): String {
        val name = UUID.randomUUID().toString() + "." + ext
        File(dir(ctx), name).writeBytes(data)
        return name
    }

    fun file(ctx: Context, name: String): File = File(dir(ctx), name)
}

fun estimateTokens(s: String): Int {
    if (s.isEmpty()) return 0
    var cjk = 0
    var other = 0
    for (ch in s) {
        if (ch.code >= 0x2E80) cjk++ else other++
    }
    return cjk + other / 4
}

// MARK: - UI 基础（光晕背景 / 毛玻璃 / 三点跳动）

val UserGradient = Brush.linearGradient(
    colors = listOf(Color(0xFF4080FF), Color(0xFF1AB3BF)),
    start = Offset(0f, 0f), end = Offset(600f, 600f)
)

var AppDarkMode = false

@Composable
fun AppBackdrop(content: @Composable () -> Unit) {
    AppDarkMode = isSystemInDarkTheme()
    Box(
        Modifier
            .fillMaxSize()
            .background(if (AppDarkMode) Color(0xFF0E1420) else Color(0xFFEDF2FD))
    ) {
        Box(
            Modifier
                .size(420.dp)
                .offset(x = (-150).dp, y = (-220).dp)
                .background(
                    Brush.radialGradient(listOf(Color(0xFF4080FF).copy(alpha = 0.35f), Color.Transparent)),
                    CircleShape
                )
        )
        Box(
            Modifier
                .size(380.dp)
                .align(Alignment.BottomEnd)
                .offset(x = 140.dp, y = 160.dp)
                .background(
                    Brush.radialGradient(listOf(Color(0xFF1AB3BF).copy(alpha = 0.32f), Color.Transparent)),
                    CircleShape
                )
        )
        Box(
            Modifier
                .size(300.dp)
                .align(Alignment.TopEnd)
                .offset(x = 110.dp, y = 60.dp)
                .background(
                    Brush.radialGradient(listOf(Color(0xFF9B5DE5).copy(alpha = 0.22f), Color.Transparent)),
                    CircleShape
                )
        )
        content()
    }
}

fun Modifier.glass(corner: Int = 20): Modifier = this
    .background(
        if (AppDarkMode) Color.White.copy(alpha = 0.12f) else Color.White.copy(alpha = 0.55f),
        RoundedCornerShape(corner.dp)
    )
    .border(
        0.5.dp,
        if (AppDarkMode) Color.White.copy(alpha = 0.25f) else Color.White.copy(alpha = 0.7f),
        RoundedCornerShape(corner.dp)
    )

// ThinkingOrbs 原版 solving（rubik）状态「正在思考」：稀疏星点球，带扭转打乱再复原。
// 算法与 20px 预设参数源自 Jakubantalik/thinking-orbs（MIT）：
// speed 1.95、count 0.088（latRings 15→4、lonDensity 40→12）、size 1.9
// （rBase 0.6→1.14、rDepth 1.7→3.23、rActive 0.3→0.57），参数与 iOS 一致。
@Composable
fun TypingDots(waitedText: String? = null) {
    val transition = rememberInfiniteTransition(label = "thinkingOrb")
    val t by transition.animateFloat(
        initialValue = 0f,
        targetValue = (2 * Math.PI).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 12566, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "t"
    )
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(7.dp)
        ) {
            Canvas(Modifier.size(20.dp)) {
                // t 每 12.566 秒走 2π，即 tt = 秒 × 0.5；原版时钟 = 秒 × 1.95
                val tt = t.toDouble() * 3.9
                val side = minOf(size.width, size.height).toDouble()
                val cx = side / 2
                val cy = side / 2
                val radius = (side / 2) * 0.82
                val yaw = tt * 0.55
                val tilt = 0.35 + 0.1 * kotlin.math.sin(tt * 0.9)
                val rs = Math.pow(side / 300, 0.6)
                val st = kotlin.math.sin(tilt)
                val ct = kotlin.math.cos(tilt)
                val sy = kotlin.math.sin(yaw)
                val cyw = kotlin.math.cos(yaw)
                fun hashD(a: Double, b: Double): Double {
                    val h = kotlin.math.sin(a * 12.9898 + b * 78.233) * 43758.5453
                    return h - Math.floor(h)
                }
                val moveCount = 14
                val slotDur = 0.42
                val cyc = 2 * moveCount * slotDur + 1.2
                val tc = tt % cyc
                val amount = DoubleArray(moveCount)
                var active = -1
                if (tc < 2 * moveCount * slotDur) {
                    val slot = Math.floor(tc / slotDur).toInt()
                    val p = (tc - slot * slotDur) / slotDur
                    val cl = minOf(1.0, p / 0.7)
                    val ep = 1 - Math.pow(1 - cl, 3.0)
                    if (slot < moveCount) {
                        for (i in 0 until slot) amount[i] = 1.0
                        amount[slot] = ep
                        active = slot
                    } else {
                        val u = 2 * moveCount - 1 - slot
                        for (i in 0 until u) amount[i] = 1.0
                        amount[u] = 1 - ep
                        active = u
                    }
                }
                data class Move(val axis: Int, val lo: Double, val hi: Double, val ang: Double)
                val moves = (0 until moveCount).map { i ->
                    val axis = minOf(2, Math.floor(hashD(i.toDouble(), 2.3) * 3).toInt())
                    val lo = -1.0 + 0.5 * minOf(3, Math.floor(hashD(i.toDouble(), 5.9) * 4).toInt())
                    val dir = if (hashD(i.toDouble(), 7.7) < 0.5) 1.0 else -1.0
                    Move(axis, lo, lo + 0.5, dir * Math.PI / 2)
                }
                data class Dot(val x: Double, val y: Double, val z: Double, val r: Double, val white: Double)
                val dots = mutableListOf<Dot>()
                val latRings = 4.0
                val lonDensity = 12.0
                for (li in 0..latRings.toInt()) {
                    val lat = -Math.PI / 2 + (li / latRings) * Math.PI
                    val cosLat = kotlin.math.cos(lat)
                    val sinLat = kotlin.math.sin(lat)
                    val lonCount = maxOf(1, Math.round(Math.abs(cosLat) * lonDensity).toInt())
                    for (lj in 0 until lonCount) {
                        val lon = (lj.toDouble() / lonCount) * 2 * Math.PI
                        var x = cosLat * kotlin.math.cos(lon)
                        var y = sinLat
                        var z = cosLat * kotlin.math.sin(lon)
                        var inActive = false
                        for (i in moves.indices) {
                            if (amount[i] <= 0) continue
                            val mv = moves[i]
                            val coord = if (mv.axis == 0) x else if (mv.axis == 1) y else z
                            if (coord < mv.lo || coord >= mv.hi) continue
                            if (i == active) inActive = true
                            val a = mv.ang * amount[i]
                            val ca = kotlin.math.cos(a)
                            val sa = kotlin.math.sin(a)
                            if (mv.axis == 0) {
                                val y2 = y * ca - z * sa
                                z = y * sa + z * ca
                                y = y2
                            } else if (mv.axis == 1) {
                                val x2 = x * ca + z * sa
                                z = -x * sa + z * ca
                                x = x2
                            } else {
                                val x2 = x * ca - y * sa
                                y = x * sa + y * ca
                                x = x2
                            }
                        }
                        val x1 = x * cyw + z * sy
                        val z1 = -x * sy + z * cyw
                        val y1 = y * ct - z1 * st
                        val z2 = y * st + z1 * ct
                        val depth = (z2 + 1) / 2
                        dots.add(
                            Dot(
                                x = cx + x1 * radius,
                                y = cy - y1 * radius,
                                z = z2,
                                r = maxOf(0.3, (1.14 + 3.23 * depth + if (inActive) 0.57 else 0.0) * rs),
                                white = 0.62 - 0.54 * depth - if (inActive) 0.14 else 0.0
                            )
                        )
                    }
                }
                dots.sortBy { it.z }
                for (dot in dots) {
                    val w = minOf(1.0, maxOf(0.0, dot.white))
                    val v = if (AppDarkMode) 1 - w else w
                    drawCircle(
                        color = Color(v.toFloat(), v.toFloat(), v.toFloat()),
                        radius = dot.r.toFloat(),
                        center = Offset(dot.x.toFloat(), dot.y.toFloat())
                    )
                }
            }
            val phase = (kotlin.math.sin(t.toDouble() * 2.2) + 1) / 2
            Text(
                "正在思考",
                fontSize = 14.sp,
                fontWeight = FontWeight.Medium,
                style = TextStyle(
                    brush = Brush.horizontalGradient(
                        colors = listOf(
                            Color.Gray.copy(alpha = (0.45 + 0.35 * phase).toFloat()),
                            Color.Gray.copy(alpha = 0.95f),
                            Color.Gray.copy(alpha = (0.45 + 0.35 * (1 - phase)).toFloat())
                        )
                    )
                )
            )
        }
        if (waitedText != null && waitedText.contains("有点慢")) {
            Text(waitedText, fontSize = 11.sp, color = Color.Gray)
        }
    }
}



// 打开链接：抓网页正文塞给模型（模型本身没有浏览器）
/// 生成文件：模型只负责出内容（CSV 或正文），App 在本地打包成 xlsx/docx/csv/txt 真文件
data class ToolCall(var id: String, var name: String, var arguments: String)

// SSH 连接：逐行 exec，每条命令一个 channel，60 秒超时
class SSHConnection(private val server: SSHServer, private val password: String) {
private var session: JschSession? = null
val isConnected: Boolean get() = session?.isConnected == true

fun connect() {
val jsch = JSch()
val sess = jsch.getSession(server.user, server.host, server.port)
sess.setPassword(password)
sess.setConfig("StrictHostKeyChecking", "no")
sess.connect(15000)
session = sess
}

fun exec(command: String): String {
val sess = session
if (sess == null || !sess.isConnected) connect()
val channel = session!!.openChannel("exec") as ChannelExec
channel.setCommand(command)
val out = channel.inputStream
val err = channel.errStream
channel.connect(10000)
val outBuf = ByteArrayOutputStream()
val errBuf = ByteArrayOutputStream()
val buf = ByteArray(8192)
val deadline = System.currentTimeMillis() + 60000
try {
while (true) {
var readAny = false
while (out.available() > 0) {
val n = out.read(buf, 0, min(buf.size, out.available()))
if (n > 0) { outBuf.write(buf, 0, n); readAny = true }
}
while (err.available() > 0) {
val n = err.read(buf, 0, min(buf.size, err.available()))
if (n > 0) { errBuf.write(buf, 0, n); readAny = true }
}
if (channel.isClosed) {
while (out.available() > 0) {
val n = out.read(buf, 0, min(buf.size, out.available()))
if (n > 0) outBuf.write(buf, 0, n)
}
while (err.available() > 0) {
val n = err.read(buf, 0, min(buf.size, err.available()))
if (n > 0) errBuf.write(buf, 0, n)
}
break
}
if (System.currentTimeMillis() > deadline) {
channel.disconnect()
throw RuntimeException("命令跑了 60 秒还没完，已断开。长命令请放到后台跑（比如 nohup ... &），再查结果。")
}
if (!readAny) Thread.sleep(50)
}
} finally {
try { channel.disconnect() } catch (e: Exception) {}
}
val stdout = outBuf.toString("UTF-8")
val stderr = errBuf.toString("UTF-8")
val exit = channel.exitStatus
val sb = StringBuilder()
if (stdout.isNotEmpty()) sb.append(stdout)
if (stderr.isNotEmpty()) {
if (sb.isNotEmpty() && !sb.endsWith("\n")) sb.append("\n")
sb.append(stderr)
}
if (sb.isEmpty()) sb.append("（命令执行完了，没有输出）")
if (exit != 0 && exit != -1) sb.append("\n[退出码 $exit]")
return sb.toString()
}

fun disconnect() {
try { session?.disconnect() } catch (e: Exception) {}
session = null
}
}

fun friendlySSHError(e: Exception): String {
val msg = (e.message ?: "").lowercase()
return when {
e is UnknownHostException || msg.contains("unknownhost") || msg.contains("no such host") ->
"地址不对或解析不了，检查服务器地址填对没有。"
msg.contains("auth fail") || msg.contains("authentication") || msg.contains("permission denied") ->
"用户名或密码不对，检查一下再试。"
msg.contains("connection refused") ->
"连不上：端口不对，或服务器上 SSH 服务没开。"
msg.contains("timeout") || msg.contains("timed out") || e is SocketTimeoutException ->
"连接超时：地址/端口可能不对，或服务器没开机、防火墙拦了。"
msg.contains("connection reset") || msg.contains("broken pipe") || msg.contains("session is down") ->
"连接断了，点重新连接再试。"
e is JSchException -> "SSH 出错了：" + (e.message ?: "连不上")
else -> e.message ?: "SSH 连不上，检查地址、端口、用户名和密码。"
}
}


// 本地 Linux：PRoot + Alpine，逐行 exec（和 SSH 终端一致，不做 PTY）
// proot 是独立进程执行（GPL-2.0-or-later，Termux 打包版），不链接进 App
object LocalLinux {
    const val ALPINE_VERSION = "3.25.1"
    private const val ROOTFS_FILE = "alpine-minirootfs-3.25.1-aarch64.tar.gz"
    private const val ROOTFS_SHA256 =
        "ec3045bc27d4fdb0a6f4405f7f8a71058477832225c03f853f062e949d442964"
    private val ROOTFS_URLS = listOf(
        "https://mirrors.tuna.tsinghua.edu.cn/alpine/v3.25/releases/aarch64/$ROOTFS_FILE",
        "https://repo.huaweicloud.com/alpine/v3.25/releases/aarch64/$ROOTFS_FILE",
        "https://dl-cdn.alpinelinux.org/alpine/v3.25/releases/aarch64/$ROOTFS_FILE"
    )
    private const val MAX_OUTPUT_BYTES = 1024 * 1024

    data class Result(val output: String, val exitCode: Int, val cwd: String, val timedOut: Boolean)

    private fun baseDir(ctx: Context) = File(ctx.filesDir, "linux")
    private fun rootfsDir(ctx: Context) = File(baseDir(ctx), "rootfs")
    private fun tmpDir(ctx: Context) = File(baseDir(ctx), "tmp")
    private fun workspaceDir(ctx: Context) = File(baseDir(ctx), "workspace")
    private fun nativeLibDir(ctx: Context) = File(ctx.applicationInfo.nativeLibraryDir)

    fun isInstalled(ctx: Context): Boolean =
        File(rootfsDir(ctx), "bin/busybox").exists() && File(rootfsDir(ctx), "sbin/apk").exists()

    fun isSupported(ctx: Context): Boolean =
        File(nativeLibDir(ctx), "libproot_exec.so").exists() &&
            File(nativeLibDir(ctx), "libproot_loader.so").exists()

    fun installedSize(ctx: Context): Long {
        val root = rootfsDir(ctx)
        if (!root.exists()) return 0
        var total = 0L
        root.walkTopDown().forEach { f ->
            if (f.isFile && !Files.isSymbolicLink(f.toPath())) total += f.length()
        }
        return total
    }

    fun formatSize(bytes: Long): String = when {
        bytes >= 1024L * 1024 * 1024 ->
            String.format(Locale.US, "%.1f GB", bytes / 1024.0 / 1024.0 / 1024.0)
        bytes >= 1024L * 1024 ->
            String.format(Locale.US, "%.1f MB", bytes / 1024.0 / 1024.0)
        bytes >= 1024L -> String.format(Locale.US, "%.0f KB", bytes / 1024.0)
        else -> "$bytes B"
    }

    // 安装：下载（清华→华为→官方，校验 sha256）→ 解压到临时目录 → 成功再改名
    // workspace 目录不动，重装/删除都保留
    fun install(ctx: Context, onProgress: (String) -> Unit) {
        if (!isSupported(ctx)) {
            throw RuntimeException("这台手机不支持本地 Linux（只支持 arm64 架构的手机）。")
        }
        val base = baseDir(ctx)
        base.mkdirs()
        tmpDir(ctx).mkdirs()
        workspaceDir(ctx).mkdirs()
        val tarFile = File(base, ROOTFS_FILE)
        downloadRootfs(tarFile, onProgress)
        val tmpRoot = File(base, "rootfs.tmp")
        deleteTree(tmpRoot)
        tmpRoot.mkdirs()
        try {
            onProgress("正在解压 Linux 系统…")
            extractTarGz(tarFile, tmpRoot) { count ->
                onProgress("正在解压 Linux 系统…（已处理 $count 个文件）")
            }
            patchRootfs(ctx, tmpRoot)
        } catch (e: Exception) {
            deleteTree(tmpRoot)
            throw RuntimeException("解压 Linux 系统失败：" + (e.message ?: "文件可能损坏，重新安装试试。"))
        }
        val rootfs = rootfsDir(ctx)
        deleteTree(rootfs)
        if (!tmpRoot.renameTo(rootfs)) {
            deleteTree(tmpRoot)
            throw RuntimeException("安装失败：系统目录改名没成功，重新安装试试。")
        }
        tarFile.delete()
        onProgress("安装完成")
    }

    // 删除环境：只删 rootfs 和下载缓存，workspace 保留
    fun deleteEnvironment(ctx: Context) {
        deleteTree(rootfsDir(ctx))
        deleteTree(File(baseDir(ctx), "rootfs.tmp"))
        File(baseDir(ctx), ROOTFS_FILE).delete()
    }

    private fun deleteTree(f: File) {
        if (!f.exists() && !Files.isSymbolicLink(f.toPath())) return
        if (Files.isSymbolicLink(f.toPath()) || !f.isDirectory) {
            f.delete()
            return
        }
        f.listFiles()?.forEach { deleteTree(it) }
        f.delete()
    }

    private fun downloadRootfs(dest: File, onProgress: (String) -> Unit) {
        var lastError = ""
        for ((index, url) in ROOTFS_URLS.withIndex()) {
            val sourceName = listOf("清华镜像", "华为镜像", "官方源")[index]
            try {
                onProgress("正在从${sourceName}下载 Linux 系统（约 4MB）…")
                downloadFile(url, dest) { done, total ->
                    if (total > 0) {
                        onProgress("正在从${sourceName}下载 Linux 系统… ${done * 100 / total}%")
                    }
                }
                onProgress("正在校验下载文件…")
                if (sha256(dest) == ROOTFS_SHA256) return
                lastError = "${sourceName}下载的文件校验不对"
                dest.delete()
            } catch (e: Exception) {
                lastError = "${sourceName}下载失败：" + (e.message ?: "网络不通")
                dest.delete()
            }
        }
        throw RuntimeException("Linux 系统下载失败（$lastError）。检查网络后再试。")
    }

    private fun downloadFile(url: String, dest: File, onProgress: (Long, Long) -> Unit) {
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.connectTimeout = 15000
        conn.readTimeout = 30000
        conn.setRequestProperty("User-Agent", "JiJianAI")
        try {
            if (conn.responseCode != 200) {
                throw RuntimeException("服务器返回 ${conn.responseCode}")
            }
            val total = conn.contentLengthLong
            var done = 0L
            var lastReport = 0L
            conn.inputStream.use { input ->
                FileOutputStream(dest).use { out ->
                    val buf = ByteArray(65536)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        done += n
                        val now = System.currentTimeMillis()
                        if (now - lastReport > 200) {
                            lastReport = now
                            onProgress(done, total)
                        }
                    }
                }
            }
            onProgress(done, total)
        } finally {
            conn.disconnect()
        }
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buf = ByteArray(65536)
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                digest.update(buf, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
    }

    // 自己写的 tar.gz 解析：ustar + GNU 长名(L/K) + pax(x/g)
    private fun extractTarGz(tarFile: File, destDir: File, onProgress: (Int) -> Unit) {
        val destCanon = destDir.canonicalPath
        val dirModes = mutableListOf<Pair<File, Int>>()
        var longName: String? = null
        var longLink: String? = null
        var paxPath: String? = null
        var paxLink: String? = null
        var count = 0
        GZIPInputStream(FileInputStream(tarFile)).use { input ->
            val header = ByteArray(512)
            while (true) {
                if (!readFully(input, header)) break
                if (header.all { it == 0.toByte() }) break
                var name = tarString(header, 0, 100)
                val prefix = tarString(header, 345, 155)
                if (prefix.isNotEmpty()) name = "$prefix/$name"
                val mode = tarOctal(header, 100, 8)
                val size = tarSize(header, 124, 12)
                val type = header[156].toInt().toChar()
                var linkName = tarString(header, 157, 100)
                val dataBlocks = ((size + 511) / 512) * 512
                when (type) {
                    'L' -> {
                        longName = String(readEntryData(input, size, dataBlocks), Charsets.UTF_8)
                            .trimEnd('\u0000')
                        continue
                    }
                    'K' -> {
                        longLink = String(readEntryData(input, size, dataBlocks), Charsets.UTF_8)
                            .trimEnd('\u0000')
                        continue
                    }
                    'x', 'g' -> {
                        val data = readEntryData(input, size, dataBlocks)
                        if (type == 'x') {
                            val parsed = parsePax(data)
                            paxPath = parsed["path"] ?: paxPath
                            paxLink = parsed["linkpath"] ?: paxLink
                        }
                        continue
                    }
                }
                if (longName != null) { name = longName!!; longName = null }
                if (longLink != null) { linkName = longLink!!; longLink = null }
                if (paxPath != null) { name = paxPath!!; paxPath = null }
                if (paxLink != null) { linkName = paxLink!!; paxLink = null }

                val rel = sanitizePath(name)
                if (rel == null) {
                    skipFully(input, dataBlocks)
                    continue
                }
                val target = File(destDir, rel)
                // 防逃逸：已有符号链接父目录指向外面时 canonical 会露馅
                val parentCanon = target.parentFile?.canonicalPath ?: destCanon
                if (parentCanon != destCanon && !parentCanon.startsWith(destCanon + File.separator)) {
                    skipFully(input, dataBlocks)
                    continue
                }
                count++
                if (count % 100 == 0) onProgress(count)
                when (type) {
                    '5' -> { // 目录
                        skipFully(input, dataBlocks)
                        if (Files.isSymbolicLink(target.toPath())) target.delete()
                        target.mkdirs()
                        dirModes.add(target to mode)
                    }
                    '2' -> { // 符号链接：原样建，guest 绝对路径链接靠 proot 解析
                        skipFully(input, dataBlocks)
                        if (!linkName.startsWith("/") && escapesRoot(rel, linkName)) continue
                        target.parentFile?.mkdirs()
                        deleteTree(target)
                        Files.createSymbolicLink(target.toPath(), File(linkName).toPath())
                    }
                    '1' -> { // 硬链接：转拷贝
                        skipFully(input, dataBlocks)
                        val srcRel = sanitizePath(linkName) ?: continue
                        val src = File(destDir, srcRel)
                        if (!src.isFile) continue
                        target.parentFile?.mkdirs()
                        deleteTree(target)
                        src.inputStream().use { ins ->
                            FileOutputStream(target).use { outs -> ins.copyTo(outs) }
                        }
                        chmodQuiet(target, mode)
                    }
                    '0', '\u0000', '7' -> { // 普通文件
                        target.parentFile?.mkdirs()
                        deleteTree(target)
                        FileOutputStream(target).use { out ->
                            copyEntryData(input, out, size, dataBlocks)
                        }
                        chmodQuiet(target, mode)
                    }
                    else -> skipFully(input, dataBlocks) // 设备/FIFO 等跳过，/dev 靠 bind
                }
            }
        }
        // 目录权限最后统一上（先上只读目录会挡住后面的写入）
        for ((dir, mode) in dirModes.asReversed()) chmodQuiet(dir, mode)
        onProgress(count)
    }

    private fun sanitizePath(name: String): String? {
        var n = name.trim()
        while (n.startsWith("./")) n = n.substring(2)
        if (n.isEmpty() || n == "." || n.startsWith("/")) return null
        val parts = n.split('/').filter { it.isNotEmpty() && it != "." }
        if (parts.isEmpty() || parts.any { it == ".." }) return null
        return parts.joinToString("/")
    }

    // 相对符号链接是否逃出 rootfs
    private fun escapesRoot(relPath: String, linkName: String): Boolean {
        val stack = relPath.split('/').dropLast(1).toMutableList()
        for (part in linkName.split('/')) {
            when (part) {
                "", "." -> {}
                ".." -> {
                    if (stack.isEmpty()) return true
                    stack.removeAt(stack.size - 1)
                }
                else -> stack.add(part)
            }
        }
        return false
    }

    private fun chmodQuiet(file: File, mode: Int) {
        if (mode <= 0) return
        try {
            Os.chmod(file.absolutePath, mode and 4095)
        } catch (e: Exception) {
        }
    }

    private fun tarString(header: ByteArray, offset: Int, length: Int): String {
        var end = offset
        while (end < offset + length && header[end] != 0.toByte()) end++
        return String(header, offset, end - offset, Charsets.UTF_8)
    }

    private fun tarOctal(header: ByteArray, offset: Int, length: Int): Int {
        val s = tarString(header, offset, length).trim().trim('\u0000').trim()
        if (s.isEmpty()) return 0
        return s.toIntOrNull(8) ?: 0
    }

    private fun tarSize(header: ByteArray, offset: Int, length: Int): Long {
        // GNU base-256 编码：首字节最高位为 1
        if (header[offset].toInt() and 0x80 != 0) {
            var value = (header[offset].toInt() and 0x7f).toLong()
            for (i in offset + 1 until offset + length) {
                value = (value shl 8) or (header[i].toInt() and 0xff).toLong()
            }
            return value
        }
        val s = tarString(header, offset, length).trim().trim('\u0000').trim()
        if (s.isEmpty()) return 0
        return s.toLongOrNull(8) ?: 0
    }

    private fun parsePax(data: ByteArray): Map<String, String> {
        val result = mutableMapOf<String, String>()
        var pos = 0
        while (pos < data.size) {
            var space = pos
            while (space < data.size && data[space] != ' '.code.toByte()) space++
            if (space >= data.size) break
            val len = String(data, pos, space - pos, Charsets.UTF_8).toIntOrNull() ?: break
            if (len <= 0 || pos + len > data.size) break
            val record = String(data, space + 1, pos + len - space - 1, Charsets.UTF_8)
                .trimEnd('\n')
            val eq = record.indexOf('=')
            if (eq > 0) result[record.substring(0, eq)] = record.substring(eq + 1)
            pos += len
        }
        return result
    }

    private fun readFully(input: InputStream, buf: ByteArray): Boolean {
        var done = 0
        while (done < buf.size) {
            val n = input.read(buf, done, buf.size - done)
            if (n < 0) return done > 0
            done += n
        }
        return true
    }

    private fun readEntryData(input: InputStream, size: Long, dataBlocks: Long): ByteArray {
        val out = ByteArrayOutputStream()
        val buf = ByteArray(8192)
        var remaining = size
        while (remaining > 0) {
            val n = input.read(buf, 0, min(buf.size.toLong(), remaining).toInt())
            if (n < 0) break
            out.write(buf, 0, n)
            remaining -= n
        }
        skipFully(input, dataBlocks - size)
        return out.toByteArray()
    }

    private fun copyEntryData(input: InputStream, out: FileOutputStream, size: Long, dataBlocks: Long) {
        val buf = ByteArray(65536)
        var remaining = size
        while (remaining > 0) {
            val n = input.read(buf, 0, min(buf.size.toLong(), remaining).toInt())
            if (n < 0) break
            out.write(buf, 0, n)
            remaining -= n
        }
        skipFully(input, dataBlocks - size)
    }

    private fun skipFully(input: InputStream, bytes: Long) {
        var remaining = bytes
        val buf = ByteArray(8192)
        while (remaining > 0) {
            val n = input.read(buf, 0, min(buf.size.toLong(), remaining).toInt())
            if (n < 0) break
            remaining -= n
        }
    }

    // 装后修补：DNS、hosts、tmp 权限（Alpine 自带 resolv.conf 多半没可用 nameserver）
    private fun patchRootfs(ctx: Context, root: File) {
        val etc = File(root, "etc")
        etc.mkdirs()
        val resolv = File(etc, "resolv.conf")
        deleteTree(resolv)
        val dns = systemDns(ctx).ifEmpty { listOf("223.5.5.5", "8.8.8.8") }
        resolv.writeText(dns.joinToString("") { "nameserver $it\n" })
        val hosts = File(etc, "hosts")
        val hostsText = if (hosts.isFile && !Files.isSymbolicLink(hosts.toPath()))
            hosts.readText() else ""
        val sb = StringBuilder(hostsText)
        if (!hostsText.contains("127.0.0.1")) sb.append("127.0.0.1 localhost\n")
        if (!hostsText.contains("::1")) sb.append("::1 localhost\n")
        if (Files.isSymbolicLink(hosts.toPath())) hosts.delete()
        hosts.writeText(sb.toString())
        for (dirName in listOf("tmp", "var/tmp")) {
            val dir = File(root, dirName)
            dir.mkdirs()
            chmodQuiet(dir, 1023) // 01777
        }
        val rootHome = File(root, "root")
        rootHome.mkdirs()
        chmodQuiet(rootHome, 448) // 0700
        File(root, "workspace").mkdirs()
    }

    private fun systemDns(ctx: Context): List<String> {
        return try {
            val cm = ctx.getSystemService(ConnectivityManager::class.java) ?: return emptyList()
            val network = cm.activeNetwork ?: return emptyList()
            val props = cm.getLinkProperties(network) ?: return emptyList()
            props.dnsServers.mapNotNull { it.hostAddress }.take(3)
        } catch (e: Exception) {
            emptyList()
        }
    }

    // 执行一条命令：proot 逐行 exec，60 秒超时用 SIGQUIT 回收（直接杀会留孤儿进程）
    fun exec(ctx: Context, command: String, cwd: String = "/root",
             timeoutSeconds: Long = 60, terminal: Boolean = false): Result {
        if (!isInstalled(ctx)) {
            throw RuntimeException("本地 Linux 还没安装，先去设置 → 本地Linux 安装。")
        }
        if (!isSupported(ctx)) {
            throw RuntimeException("这台手机不支持本地 Linux（只支持 arm64 架构的手机）。")
        }
        val base = baseDir(ctx)
        val tmp = tmpDir(ctx)
        tmp.mkdirs()
        workspaceDir(ctx).mkdirs()
        prepareTalloc(ctx, tmp)
        val nativeDir = nativeLibDir(ctx)
        val rootfs = rootfsDir(ctx)
        val shell = if (File(rootfs, "bin/bash").canExecute()) "/bin/bash" else "/bin/sh"
        val startDir = cwd.ifEmpty { "/root" }
        val guestEnv = mutableListOf(
            "/usr/bin/env", "-i",
            "HOME=/root",
            "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
            "LANG=C.UTF-8"
        )
        if (terminal) guestEnv.add("TERM=xterm-256color")
        val argv = mutableListOf(
            File(nativeDir, "libproot_exec.so").absolutePath,
            "--root-id",
            "--link2symlink",
            "--kill-on-exit",
            "-r", rootfs.absolutePath,
            "-w", startDir,
            "-b", workspaceDir(ctx).absolutePath + ":/workspace",
            "-b", "/dev",
            "-b", "/proc",
            "-b", "/sys"
        )
        argv.addAll(guestEnv)
        argv.add(shell)
        argv.add("-lc")
        // 跑完打印当前目录标记，终端靠它保持 cd 状态
        argv.add("cd -- \"\$1\" 2>/dev/null || cd /root; eval \"\$2\"; __ec=\$?; " +
            "printf '\\n__JIDIR__%s\\n' \"\$PWD\"; exit \$__ec")
        argv.add("sh")
        argv.add(startDir)
        argv.add(command)

        // 经 /system/bin/sh 启动：清掉 ART 继承的信号屏蔽，proot 才能收到停止信号
        val builder = ProcessBuilder(listOf("/system/bin/sh", "-c", "exec \"\$@\"", "sh") + argv)
        builder.directory(base)
        val env = builder.environment()
        env["PROOT_LOADER"] = File(nativeDir, "libproot_loader.so").absolutePath
        env["PROOT_TMP_DIR"] = tmp.absolutePath
        env["TMPDIR"] = tmp.absolutePath
        env["LD_LIBRARY_PATH"] = tmp.absolutePath + ":" + nativeDir.absolutePath
        val process = try {
            builder.start()
        } catch (e: Exception) {
            throw RuntimeException("本地 Linux 启动失败：" + (e.message ?: "proot 跑不起来"))
        }
        try {
            process.outputStream.close()
        } catch (e: Exception) {
        }
        val outBuf = BoundedBuffer(MAX_OUTPUT_BYTES)
        val errBuf = BoundedBuffer(MAX_OUTPUT_BYTES)
        val outThread = Thread { readStream(process.inputStream, outBuf) }
        val errThread = Thread { readStream(process.errorStream, errBuf) }
        outThread.start()
        errThread.start()
        val finished = process.waitFor(timeoutSeconds, TimeUnit.SECONDS)
        var timedOut = false
        if (!finished) {
            timedOut = true
            quitProcess(process)
        }
        outThread.join(3000)
        errThread.join(3000)
        val exitCode = try {
            process.exitValue()
        } catch (e: Exception) {
            -1
        }
        var stdout = outBuf.text()
        val stderr = errBuf.text()
        var newCwd = startDir
        val marker = "\n__JIDIR__"
        val markerIdx = stdout.lastIndexOf(marker)
        if (markerIdx >= 0) {
            val tail = stdout.substring(markerIdx + marker.length)
            val dir = tail.substringBefore("\n").trimmed()
            if (dir.startsWith("/")) newCwd = dir
            stdout = stdout.substring(0, markerIdx)
            if (stdout.isNotEmpty() && !stdout.endsWith("\n")) stdout += "\n"
        }
        val sb = StringBuilder()
        if (stdout.isNotEmpty()) sb.append(stdout)
        if (stderr.isNotEmpty()) {
            if (sb.isNotEmpty() && !sb.endsWith("\n")) sb.append("\n")
            sb.append(stderr)
        }
        if (outBuf.truncated || errBuf.truncated) {
            if (sb.isNotEmpty() && !sb.endsWith("\n")) sb.append("\n")
            sb.append("[输出太长，只显示了前面一部分]\n")
        }
        if (timedOut) {
            if (sb.isNotEmpty() && !sb.endsWith("\n")) sb.append("\n")
            sb.append("[命令跑了 $timeoutSeconds 秒还没完，已停掉。长命令请放到后台跑（比如 nohup ... &），再查结果。]\n")
        }
        if (sb.isEmpty()) sb.append("（命令执行完了，没有输出）\n")
        if (!timedOut && exitCode != 0 && exitCode != -1) {
            if (!sb.endsWith("\n")) sb.append("\n")
            sb.append("[退出码 $exitCode]\n")
        }
        return Result(sb.toString(), exitCode, newCwd, timedOut)
    }

    private class BoundedBuffer(private val cap: Int) {
        private val buf = ByteArrayOutputStream()
        var truncated = false
            private set

        @Synchronized
        fun write(bytes: ByteArray, length: Int) {
            val room = cap - buf.size()
            if (room <= 0) {
                truncated = true
                return
            }
            if (length > room) {
                buf.write(bytes, 0, room)
                truncated = true
            } else {
                buf.write(bytes, 0, length)
            }
        }

        @Synchronized
        fun text(): String = buf.toString("UTF-8")
    }

    private fun readStream(input: InputStream, buf: BoundedBuffer) {
        try {
            val chunk = ByteArray(8192)
            while (true) {
                val n = input.read(chunk)
                if (n < 0) break
                buf.write(chunk, n)
            }
        } catch (e: Exception) {
        }
    }

    // 超时回收：SIGQUIT 让 proot 杀光并回收全部 guest 子进程，再不行才强杀
    private fun quitProcess(process: Process) {
        val pid = processPid(process)
        if (pid > 0) {
            try {
                Os.kill(pid, OsConstants.SIGQUIT)
            } catch (e: Exception) {
            }
        }
        if (!process.waitFor(3, TimeUnit.SECONDS)) {
            try {
                process.destroyForcibly()
            } catch (e: Exception) {
            }
            process.waitFor(2, TimeUnit.SECONDS)
        }
    }

    private fun processPid(process: Process): Int {
        try {
            val method = process.javaClass.getMethod("pid")
            val value = method.invoke(process)
            if (value is Number) return value.toInt()
        } catch (e: Exception) {
        }
        try {
            val field = process.javaClass.getDeclaredField("pid")
            field.isAccessible = true
            return field.getInt(process)
        } catch (e: Exception) {
        }
        val match = Regex("pid=(\\d+)").find(process.toString())
        return match?.groupValues?.get(1)?.toIntOrNull() ?: -1
    }

    // proot 要的库名是 libtalloc.so.2，安卓打包只认 lib*.so，运行时拷一份改名
    private fun prepareTalloc(ctx: Context, tmp: File) {
        val src = File(nativeLibDir(ctx), "libtalloc.so")
        val dest = File(tmp, "libtalloc.so.2")
        if (!src.exists()) return
        if (dest.exists() && dest.length() == src.length()) return
        src.inputStream().use { ins ->
            FileOutputStream(dest).use { outs -> ins.copyTo(outs) }
        }
    }
}

/// App 工具：模型在聊天里能自己调用的能力，执行结果喂回模型继续下一步
object AppTools {
    fun definitions(store: Store? = null): JSONArray {
        fun tool(name: String, desc: String, props: JSONObject, required: List<String>): JSONObject {
            val params = JSONObject().put("type", "object").put("properties", props)
                .put("required", JSONArray(required))
            return JSONObject().put("type", "function")
                .put("function", JSONObject().put("name", name).put("description", desc).put("parameters", params))
        }
        fun str(desc: String) = JSONObject().put("type", "string").put("description", desc)
        val arr = definitionsBase()
        val ssh = store?.activeSSH
        if (store != null && store.linuxInstalledVersion != null) {
            arr.put(tool("shell_exec",
                "在手机本地 Linux（Alpine）里执行一条命令，返回输出。可以 apk add 装软件（比如 apk add python3），工作区是 /workspace，文件放那里。只在用户要求跑命令、装软件、处理文件、查系统状态时用；普通聊天不要用。命令一条一行，单条最多跑 60 秒，长命令放后台跑再查结果。用户让你执行就直接执行，不要反问、不要等确认。",
                JSONObject().put("command", str("要执行的命令")), listOf("command")))
        }
        if (store != null && ssh != null) {
            arr.put(tool("ssh_exec",
                "在用户服务器「${ssh.name}」上通过 SSH 执行一条命令，返回输出。只在用户要求操作服务器/云电脑、查服务器状态、跑脚本时用；普通聊天不要用。命令一条一行，长命令放后台跑再查结果。用户让你执行就直接执行，不要反问、不要等确认。",
                JSONObject().put("command", str("要执行的命令")), listOf("command")))
        }
        return arr
    }

    private fun definitionsBase(): JSONArray {
        fun tool(name: String, desc: String, props: JSONObject, required: List<String>): JSONObject {
            val params = JSONObject().put("type", "object").put("properties", props)
                .put("required", JSONArray(required))
            return JSONObject().put("type", "function")
                .put("function", JSONObject().put("name", name).put("description", desc).put("parameters", params))
        }
        fun str(desc: String) = JSONObject().put("type", "string").put("description", desc)
        return JSONArray()
            .put(tool("fetch_url", "打开一个链接，抓取网页正文。用户给了链接、或需要看网页内容时用。动态加载的页面会自动读它的数据接口。",
                JSONObject().put("url", str("要打开的完整链接")), listOf("url")))
            .put(tool("browse_web", "用 App 内置浏览器打开网址，等页面渲染完再读正文。普通链接先用 fetch_url；页面是动态加载、fetch_url 读不到内容、或用户明确让浏览网页时用这个。",
                JSONObject().put("url", str("要打开的完整链接")), listOf("url")))
            .put(tool("download_lanzou", "下载蓝奏云分享链接的文件并解开读取内容（脚本、文本等）。用户给蓝奏云链接时用。",
                JSONObject().put("url", str("蓝奏云分享链接")).put("code", str("提取码，没有就留空")), listOf("url")))
            .put(tool("generate_file", "生成一个真文件发给用户（Excel/Word/CSV/txt/Markdown）。用户要文件、或内容适合做成文件时用。Excel/CSV 的 content 给 CSV 文本（第一行表头）；Word/txt/Markdown 给正文，第一行标题。",
                JSONObject().put("kind", str("xlsx、docx、csv、txt、md 之一"))
                    .put("filename", str("文件名，不带扩展名"))
                    .put("content", str("文件内容")), listOf("kind", "content")))
            .put(tool("generate_image", "生成一张图片发给用户。",
                JSONObject().put("prompt", str("图片描述")).put("size", str("1024x1024、1536x1024 或 1024x1536，可不填")), listOf("prompt")))
            .put(tool("current_time", "获取当前日期时间。", JSONObject(), emptyList()))
            .put(tool("add_provider", "把一套新的服务商配置填进 App 设置并切换为当前服务商。用户让你添加服务商、或给了新的接口地址/sk/模型名让你配置时用，不要让用户自己去设置页填。",
                JSONObject().put("name", str("服务商名字，用户没给就自己起一个"))
                    .put("base_url", str("接口地址，比如 https://api.example.com/v1"))
                    .put("api_key", str("sk（API Key）"))
                    .put("model", str("模型名，用户没给可留空")),
                listOf("base_url", "api_key")))
    }

    fun label(name: String, arguments: String): String {
        val args = parse(arguments)
        return when (name) {
            "fetch_url" -> "打开链接 " + (try { java.net.URL(args.optString("url")).host } catch (e: Exception) { "" })
            "browse_web" -> "浏览网页 " + (try { java.net.URL(args.optString("url")).host } catch (e: Exception) { "" })
            "download_lanzou" -> "下载蓝奏云文件"
            "generate_file" -> "生成文件 ${args.optString("filename")}.${args.optString("kind")}"
            "generate_image" -> "生成图片"
            "current_time" -> "看当前时间"
            "add_provider" -> "添加服务商 " + args.optString("name")
            "ssh_exec" -> "SSH 执行命令"
            "shell_exec" -> "本地Linux执行命令"
            else -> name
        }
    }

    private fun parse(arguments: String): JSONObject =
        try { JSONObject(arguments) } catch (e: Exception) { JSONObject() }

    suspend fun execute(name: String, arguments: String, store: Store,
                        attach: (Attachment?, String?) -> Unit): String {
        val args = parse(arguments)
        return when (name) {
            "fetch_url" -> {
                val url = args.optString("url")
                if (url.isEmpty()) "链接不对，打不开。"
                else if (LinkFetcher.isLanzou(url)) {
                    withContext(Dispatchers.IO) { LinkFetcher.downloadLanzou(url, args.optString("code")) }
                        ?: "蓝奏云链接没下载下来，可能是要提取码或被拦了。"
                } else {
                    withContext(Dispatchers.IO) { LinkFetcher.fetchText(url) }
                        ?: "链接没打开，可能是要登录或被网站拦了。不要编造内容，如实告诉用户。"
                }
            }
            "browse_web" -> {
                val url = args.optString("url")
                if (!url.startsWith("http://") && !url.startsWith("https://")) "链接不对，打不开。"
                else WebBrowser.read(store.appContext, url)
                    ?: "网页没打开，可能是要登录或被网站拦了。不要编造内容，如实告诉用户。"
            }
            "download_lanzou" -> {
                val url = args.optString("url")
                if (url.isEmpty()) "链接不对。"
                else withContext(Dispatchers.IO) { LinkFetcher.downloadLanzou(url, args.optString("code")) }
                    ?: "没下载下来，可能是提取码不对或被拦了。不要编造内容。"
            }
            "generate_file" -> {
                val kind = args.optString("kind").ifEmpty { "docx" }
                val f = FileGen.build(kind, args.optString("filename").ifEmpty { "汇总文件" },
                                      args.optString("content"))
                if (f == null) "文件没做出来，内容太少或格式不对。"
                else {
                    attach(Attachment(name = f.first, kind = "genfile",
                        fileData = Base64.encodeToString(f.second, Base64.NO_WRAP)), null)
                    "文件 ${f.first} 已生成并发出，用户点聊天里的文件卡片就能分享保存。回复时简单告诉用户文件做好了，不要再把全部内容重复一遍。"
                }
            }
            "generate_image" -> {
                val prompt = args.optString("prompt")
                val size = args.optString("size").ifEmpty { "1024x1024" }
                val ip = store.imageProvider
                val chosen = (ip.imageModel ?: "").trimmed()
                var data: ByteArray? = null
                if (ImageModelPicker.keywords.any { chosen.lowercase().contains(it) }) {
                    data = try {
                        store.clientFor(ip).generateImage(chosen, prompt, size)
                    } catch (e: Exception) { null }
                }
                if (data == null) data = withContext(Dispatchers.IO) { FreeImage.fetch(prompt, size) }
                if (data != null) {
                    attach(null, Base64.encodeToString(data, Base64.NO_WRAP))
                    "图片已生成并发出。"
                } else "图片没生成出来，如实告诉用户。"
            }
            "current_time" -> {
                val f = java.text.SimpleDateFormat("yyyy-MM-dd HH:mm EEEE", java.util.Locale.CHINA)
                f.format(java.util.Date())
            }
            "add_provider" -> {
                val baseURL = args.optString("base_url").trimmed()
                val apiKey = args.optString("api_key").trimmed()
                if (baseURL.isEmpty() || apiKey.isEmpty()) {
                    "接口地址或 sk 是空的，没添加成。用户给了就直接填，不要反问。"
                } else {
                    var model = args.optString("model").trimmed()
                    var fetched: List<String> = emptyList()
                    if (model.isEmpty()) {
                        // 用户没给模型名：自己拉模型列表挑一个能聊天的填上，
                        // 不然切过去没模型，下一句就被弹回设置页
                        fetched = try {
                            APIClient(baseURL, apiKey).listModels()
                        } catch (e: Exception) {
                            emptyList()
                        }
                        val skip = listOf("embedding", "image", "dall", "whisper", "tts",
                            "rerank", "moderation", "sora", "veo", "kling", "video", "audio")
                        model = fetched.firstOrNull { m ->
                            skip.none { m.lowercase().contains(it) }
                        } ?: fetched.firstOrNull() ?: ""
                    }
                    val p = store.addProvider(args.optString("name").trimmed(), baseURL, apiKey,
                        model = model)
                    if (fetched.isNotEmpty()) {
                        store.updateActive { it.copy(models = fetched) }
                    }
                    if (p.model.isEmpty()) {
                        "服务商「${p.name}」已添加并切换，但没拉到模型列表、模型名还是空的。" +
                            "如实告诉用户：服务商填好了，就差在设置 → 模型里选一个模型名。"
                    } else {
                        "服务商「${p.name}」已添加并切换为当前服务商，模型 ${p.model}。" +
                            "告诉用户添加好了，可以直接聊。"
                    }
                }
            }
            "ssh_exec" -> {
                val server = store.activeSSH
                val command = args.optString("command").trimmed()
                when {
                    server == null ->
                        "还没添加 SSH 服务器，如实告诉用户去设置 → SSH 添加一台服务器，添加后 AI 就能直接用。"
                    command.isEmpty() -> "命令是空的，没执行。"
                    else -> withContext(Dispatchers.IO) {
                        val conn = SSHConnection(server, store.sshPassword(server))
                        try {
                            conn.connect()
                            conn.exec(command).take(8000)
                        } catch (e: Exception) {
                            "SSH 执行失败：" + friendlySSHError(e)
                        } finally {
                            conn.disconnect()
                        }
                    }
                }
            }
            "shell_exec" -> {
                val command = args.optString("command").trimmed()
                when {
                    store.linuxInstalledVersion == null ->
                        "本地 Linux 还没安装，如实告诉用户去设置 → 本地Linux 点「安装Linux环境」，装好后 AI 就能直接用。"
                    command.isEmpty() -> "命令是空的，没执行。"
                    else -> withContext(Dispatchers.IO) {
                        try {
                            store.linuxExec(command).output.take(8000)
                        } catch (e: Exception) {
                            "本地 Linux 执行失败：" + (e.message ?: "命令没跑起来")
                        }
                    }
                }
            }
            else -> "没有这个工具。"
        }
    }
}


/// AI 内置浏览器：WebView 打开网址、等渲染、读正文喂回模型
object WebBrowser {
    suspend fun read(context: Context, url: String): String? {
        return withTimeoutOrNull(25_000) {
            withContext(Dispatchers.Main) {
                suspendCancellableCoroutine { cont ->
                    val wv = WebView(context)
                    wv.settings.javaScriptEnabled = true
                    wv.settings.domStorageEnabled = true
                    wv.settings.userAgentString =
                        "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36"
                    var resumed = false
                    fun finish(text: String?) {
                        if (!resumed) {
                            resumed = true
                            try { wv.stopLoading(); wv.destroy() } catch (e: Exception) { }
                            if (cont.isActive) cont.resume(text)
                        }
                    }
                    wv.webViewClient = object : WebViewClient() {
                        override fun onPageFinished(view: WebView?, u: String?) {
                            view?.postDelayed({
                                view.evaluateJavascript(
                                    "(document.title || '') + '\\n' + (document.body ? document.body.innerText : '')"
                                ) { raw ->
                                    val text = try {
                                        org.json.JSONArray("[" + (raw ?: "null") + "]").optString(0)
                                    } catch (e: Exception) { "" }
                                    val clean = text.trim()
                                    finish(if (clean.isEmpty()) null else clean.take(8000))
                                }
                            }, 1500)
                        }
                        override fun onReceivedError(
                            view: WebView?, request: android.webkit.WebResourceRequest?,
                            error: android.webkit.WebResourceError?
                        ) {
                            if (request?.isForMainFrame == true) finish(null)
                        }
                    }
                    cont.invokeOnCancellation {
                        try { wv.stopLoading(); wv.destroy() } catch (e: Exception) { }
                    }
                    wv.loadUrl(url)
                }
            }
        }
    }
}

object FileGen {
fun kind(text: String): String? {
val t = text.trimmed()
if (t.isEmpty()) return null
val verb = "(给我|发给我|生成|导出|做成|整理成|转换成|转成|做一个|做个|要一个|来一个|给我一个|给我做)"
val kinds = listOf(
"xlsx" to "(?i)(excel|xlsx|表格文件)",
"docx" to "(?i)(word|docx)",
"csv" to "(?i)csv",
"md" to "(?i)(markdown|md文件)",
"txt" to "(txt|文本文件|记事本)"
)
for ((kind, pat) in kinds) {
if (Regex(verb + "[^，。,.]{0,10}" + pat).containsMatchIn(t) ||
Regex(pat + "[^，。,.]{0,6}(给我|发给我|导出|生成)").containsMatchIn(t)) return kind
}
if (Regex("(给我|发给我)(一个|一份)?文件").containsMatchIn(t)) return "docx"
return null
}

fun instruction(kind: String): String = when (kind) {
"xlsx", "csv" -> "把上面对话里用户要的内容整理成一张表。只输出 CSV 内容本身，第一行是表头，不要任何解释、不要代码块标记、不要说你做不了文件。字段里有逗号或换行时用英文双引号把字段包起来。内容要完整，不要省略行。"
"md" -> "把上面对话里用户要的内容写成 Markdown 文档。只输出文档本身，不要任何解释、不要代码块标记、不要说你做不了文件。第一行用 # 写标题。"
"txt" -> "把上面对话里用户要的内容写成纯文本。只输出文本本身，不要任何解释、不要代码块标记、不要说你做不了文件。第一行是标题。"
else -> "把上面对话里用户要的内容写成一篇文档。只输出文档正文本身，不要任何解释、不要代码块标记、不要说你做不了文件。第一行是标题，段落之间空一行；如果是表格内容，每行用制表符或空格分隔列。"
}

fun build(kind: String, title: String, modelText: String): Pair<String, ByteArray>? {
var text = modelText.trim()
if (text.startsWith("```")) {
text = text.replace(Regex("^```[a-zA-Z]*\\n?"), "")
if (text.endsWith("```")) text = text.dropLast(3)
text = text.trim()
}
if (text.length < 2) return null
val base = fileBase(title)
return when (kind) {
"xlsx" -> {
val rows = parseCSV(text)
if (rows.isEmpty()) null else (base + ".xlsx") to xlsx(rows)
}
"csv" -> (base + ".csv") to ("\uFEFF" + text).toByteArray(Charsets.UTF_8)
"md" -> (base + ".md") to text.toByteArray(Charsets.UTF_8)
"txt" -> (base + ".txt") to text.toByteArray(Charsets.UTF_8)
else -> (base + ".docx") to docx(text)
}
}

private fun fileBase(title: String): String {
var t = title.trimmed()
if (t.isEmpty() || t == "新对话" || t.contains("://")) t = "汇总文件"
t = t.replace(Regex("[/\\\\:*?\"<>|]"), "")
if (t.length > 24) t = t.take(24)
return t.ifEmpty { "汇总文件"}
}

fun parseCSV(text: String): List<List<String>> {
val rows = mutableListOf<List<String>>()
var row = mutableListOf<String>()
val field = StringBuilder()
var inQuotes = false
var i = 0
while (i < text.length) {
val c = text[i]
if (inQuotes) {
if (c == '"') {
if (i + 1 < text.length && text[i + 1] == '"') { field.append('"'); i++}
else inQuotes = false
} else field.append(c)
} else if (c == '"' && field.isEmpty()) {
inQuotes = true
} else if (c == ',' || c == '\t') {
row.add(field.toString()); field.setLength(0)
} else if (c == '\n' || c == '\r') {
if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++
row.add(field.toString()); field.setLength(0)
if (!(row.size == 1 && row[0].isEmpty())) rows.add(row)
row = mutableListOf()
} else field.append(c)
i++
}
if (field.isNotEmpty() || row.isNotEmpty()) { row.add(field.toString()); rows.add(row)}
return rows
}

private fun esc(s: String): String = s.replace("&", "&amp;").replace("<", "&lt;")
.replace(">", "&gt;").replace("\"", "&quot;")

private fun colName(n0: Int): String {
var n = n0
var out = ""
do {
out = ('A' + (n % 26)).toString() + out
n = n / 26 - 1
} while (n >= 0)
return out
}

private fun xlsx(rows: List<List<String>>): ByteArray {
val sb = StringBuilder()
sb.append("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>")
sb.append("<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><sheetData>")
for ((r, row) in rows.withIndex()) {
sb.append("<row r=\"${r + 1}\">")
for ((c, v) in row.withIndex()) {
val ref = colName(c) + (r + 1)
if (v.matches(Regex("^-?\\d+(\\.\\d+)?$"))) {
sb.append("<c r=\"$ref\"><v>$v</v></c>")
} else {
sb.append("<c r=\"$ref\" t=\"inlineStr\"><is><t xml:space=\"preserve\">${esc(v)}</t></is></c>")
}
}
sb.append("</row>")
}
sb.append("</sheetData></worksheet>")
return zipStore(listOf(
"[Content_Types].xml" to "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/></Types>",
"_rels/.rels" to "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>",
"xl/workbook.xml" to "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets><sheet name=\"汇总\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>",
"xl/_rels/workbook.xml.rels" to "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet1.xml\"/></Relationships>",
"xl/worksheets/sheet1.xml" to sb.toString()
))
}

private fun docx(text: String): ByteArray {
val sb = StringBuilder()
sb.append("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>")
sb.append("<w:document xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"><w:body>")
for ((i, line) in text.split("\n").withIndex()) {
val t = line.trim()
if (t.isEmpty()) continue
if (i == 0) {
sb.append("<w:p><w:pPr><w:jc w:val=\"center\"/></w:pPr><w:r><w:rPr><w:b/><w:sz w:val=\"36\"/></w:rPr><w:t xml:space=\"preserve\">${esc(t)}</w:t></w:r></w:p>")
} else {
sb.append("<w:p><w:r><w:rPr><w:sz w:val=\"24\"/></w:rPr><w:t xml:space=\"preserve\">${esc(t)}</w:t></w:r></w:p>")
}
}
sb.append("</w:body></w:document>")
return zipStore(listOf(
"[Content_Types].xml" to "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/></Types>",
"_rels/.rels" to "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/></Relationships>",
"word/document.xml" to sb.toString()
))
}

private fun zipStore(parts: List<Pair<String, String>>): ByteArray {
val bos = java.io.ByteArrayOutputStream()
java.util.zip.ZipOutputStream(bos).use { zip ->
for ((name, content) in parts) {
zip.putNextEntry(java.util.zip.ZipEntry(name))
zip.write(content.toByteArray(Charsets.UTF_8))
zip.closeEntry()
}
}
return bos.toByteArray()
}
}

object LinkFetcher {
fun urls(text: String): List<String> {
val out = mutableListOf<String>()
for (m in Regex("""https?://[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+""").findAll(text)) {
val u = m.value.trimEnd('。', '，', '；', '、', '）', ')', '】', '」')
if (u !in out) out.add(u)
if (out.size >= 3) break
}
return out
}

fun fetchText(url: String): String? {
return try {
val conn = URL(url).openConnection() as HttpURLConnection
conn.connectTimeout = 20000
conn.readTimeout = 20000
conn.instanceFollowRedirects = true
conn.setRequestProperty(
"User-Agent",
"Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36"
)
conn.setRequestProperty("Accept-Language", "zh-CN,zh;q=0.9")
if (conn.responseCode !in 200..399) return null
val bytes = conn.inputStream.readBytes()
var html = String(bytes, Charsets.UTF_8)
if (html.contains("�")) html = String(bytes, charset("GB18030"))
var t = html
for (tag in listOf("script", "style", "noscript", "svg", "head")) {
t = t.replace(Regex("<$tag[\\s\\S]*?</$tag>", RegexOption.IGNORE_CASE), " ")
}
t = t.replace(Regex("<br\\s*/?>|</p>|</div>|</li>|</tr>|</h\\d>", RegexOption.IGNORE_CASE), "\n")
t = t.replace(Regex("<[^>]+>"), " ")
for ((a, b) in listOf(
"&nbsp;" to " ", "&amp;" to "&", "&lt;" to "<", "&gt;" to ">",
"&quot;" to "\"", "&#39;" to "'", "&middot;" to "·"
)) t = t.replace(a, b)
val text = t.lines().map { it.trim() }.filter { it.isNotEmpty() }.joinToString("\n")
if (text.length <= 20) return null
if (text.contains("加载中") || text.contains("数据加载")) {
val dyn = dynamicAPIText(html, url)
if (!dyn.isNullOrEmpty()) return (dyn + "\n\n【页面静态文字】\n" + text).take(30000)
}
text.take(20000)
} catch (e: Exception) {
null
}
}

// 有些页面正文是打开后才用接口加载的（静态文字只有“数据加载中”）：
// 找到页面脚本里调用的 /api/ 接口，直接读它返回的数据喂给模型
private fun dynamicAPIText(html: String, base: String): String? {
val apiPaths = mutableListOf<String>()
val baseHost = try { URL(base).host } catch (e: Exception) { "" }
for (src in Regex("""<script[^>]+src=["']([^"']+)["']""", RegexOption.IGNORE_CASE).findAll(html).take(6)) {
val jsURL = try { URL(URL(base), src.groupValues[1]) } catch (e: Exception) { continue }
if (jsURL.host != baseHost) continue
val js = httpGet(jsURL.toString())?.let { String(it, Charsets.UTF_8) } ?: continue
for (m in Regex("""(?:fetch|axios\.get)\(\s*["'](/api/[^"']+)["']""").findAll(js)) {
if (m.groupValues[1] !in apiPaths) apiPaths.add(m.groupValues[1])
}
if (apiPaths.size >= 3) break
}
for (path in apiPaths.take(3)) {
val apiURL = try { URL(URL(base), path).toString() } catch (e: Exception) { continue }
val data = httpGet(apiURL) ?: continue
val summary = summarizeJSON(String(data, Charsets.UTF_8))
if (!summary.isNullOrEmpty()) return summary
}
return null
}

private fun summarizeJSON(json: String): String? {
val arr: JSONArray = try {
val trimmed = json.trim()
if (trimmed.startsWith("[")) JSONArray(trimmed) else {
val obj = JSONObject(trimmed)
var best = JSONArray()
val it = obj.keys()
while (it.hasNext()) {
val v = obj.opt(it.next())
if (v is JSONArray && v.length() > best.length()) best = v
}
best
}
} catch (e: Exception) { return null }
if (arr.length() == 0) return null
val keys = listOf("filename", "name", "title", "file_type", "type", "download_count", "downloads", "upload_time", "created_at", "date", "description", "desc", "id")
val lines = mutableListOf("【这个页面打开后动态加载的数据，共 ${arr.length()} 条，以下是前 ${minOf(arr.length(), 200)} 条】")
for (i in 0 until minOf(arr.length(), 200)) {
val item = arr.opt(i)
if (item is JSONObject) {
val parts = mutableListOf<String>()
for (k in keys) {
if (!item.has(k) || item.isNull(k)) continue
val v = item.opt(k)
if (v is JSONArray || v is JSONObject) continue
val s = v.toString().trim()
if (s.isNotEmpty()) parts.add(s.take(80))
}
if (parts.isNotEmpty()) lines.add(parts.joinToString(" | ").take(240))
} else if (item != null) {
lines.add(item.toString().take(240))
}
}
return if (lines.size > 1) lines.joinToString("\n") else null
}

fun isLanzou(url: String): Boolean {
val h = try { URL(url).host.lowercase() } catch (e: Exception) { "" }
return h.contains("lanzou") || h.contains("woozooo")
}

fun extractCode(text: String): String {
val m = Regex("""(?:提取码|密码|访问码)\s*[:：]?\s*([A-Za-z0-9]{3,8})""").find(text)
return m?.groupValues?.get(1) ?: ""
}

private fun httpGet(url: String, referer: String? = null): ByteArray? {
return try {
val conn = URL(url).openConnection() as HttpURLConnection
conn.connectTimeout = 30000
conn.readTimeout = 30000
conn.instanceFollowRedirects = true
conn.setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36")
if (referer != null) conn.setRequestProperty("Referer", referer)
if (conn.responseCode !in 200..399) null else conn.inputStream.readBytes()
} catch (e: Exception) { null }
}

// 蓝奏云：带提取码把文件真下载下来，压缩包解开读里面的文本
fun downloadLanzou(url: String, code: String): String? {
val page = httpGet(url)?.let { String(it, Charsets.UTF_8) } ?: return null
val fileName = Regex("""<div class="md">([^<]+)""").find(page)?.groupValues?.get(1)?.trim() ?: "蓝奏云文件"
val tp = Regex("""link\.href = '([^']+)'""").find(page)?.groupValues?.get(1) ?: return null
val tpURL = URL(URL(url), tp).toString()
val tpPage = httpGet(tpURL, url)?.let { String(it, Charsets.UTF_8) } ?: return null
val ajax = Regex("""url : '(https://[^']+ajaxfile\.php\?file=\d+)'""").find(tpPage)?.groupValues?.get(1) ?: return null
val sign = Regex("""var vidksek = '([^']+)'""").find(tpPage)?.groupValues?.get(1) ?: return null
val resp = try {
val conn = URL(ajax).openConnection() as HttpURLConnection
conn.requestMethod = "POST"
conn.doOutput = true
conn.connectTimeout = 30000
conn.readTimeout = 30000
conn.setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36")
conn.setRequestProperty("Referer", url)
conn.setRequestProperty("Content-Type", "application/x-www-form-urlencoded")
conn.outputStream.use { it.write("action=downprocess&sign=$sign&p=$code&kd=1".toByteArray()) }
if (conn.responseCode !in 200..399) return null
String(conn.inputStream.readBytes(), Charsets.UTF_8)
} catch (e: Exception) { return null }
val obj = try { JSONObject(resp) } catch (e: Exception) { return null }
if (obj.optString("zt") != "1") return null
val dl = obj.optString("dom") + "/file/" + obj.optString("url")
val data = httpGet(dl, url) ?: return null
if (data.size > 20_000_000) return null
return describe(fileName, data)
}

private val textExts = setOf("py","js","ts","json","md","txt","html","css","java","kt","swift","sh","yml","yaml","xml","csv","ini","cfg","toml","c","cpp","h","go","rs","php","rb","log")

fun describe(fileName: String, data: ByteArray): String {
val sizeKB = maxOf(1, data.size / 1024)
if (data.size > 4 && data[0] == 0x50.toByte() && data[1] == 0x4B.toByte()) {
val names = mutableListOf<String>()
val texts = mutableListOf<Pair<String, String>>()
try {
ZipInputStream(ByteArrayInputStream(data)).use { zip ->
var e = zip.nextEntry
while (e != null) {
if (!e.isDirectory) {
names.add(e.name)
val ext = e.name.substringAfterLast('.', "").lowercase()
if (ext in textExts) {
val bytes = zip.readBytes()
var t = String(bytes, Charsets.UTF_8)
if (t.contains("�")) t = String(bytes, charset("GB18030"))
texts.add(e.name to t)
}
}
e = zip.nextEntry
}
}
} catch (ex: Exception) { }
val out = StringBuilder("【已从蓝奏云下载并解开 $fileName（$sizeKB KB），里面有 ${names.size} 个文件：${names.joinToString("、")}】\n")
var budget = 60000
for ((name, t) in texts) {
if (budget <= 0) break
val take = t.take(budget)
budget -= take.length
out.append("\n----- 文件 $name -----\n$take\n")
}
if (texts.isEmpty()) out.append("（包里没有可直接读的文本文件，请根据文件名分析，并如实说明）")
return out.toString()
}
val t = String(data, Charsets.UTF_8)
if (!t.contains('\u0000') && !t.contains("�")) {
return "【已从蓝奏云下载 $fileName（$sizeKB KB），内容如下】\n" + t.take(60000)
}
return "【已从蓝奏云下载 $fileName（$sizeKB KB），是二进制文件，读不了内容，请根据文件名分析并如实说明】"
}
}


// MARK: - Markdown 解析

sealed interface MdBlock {
    data class Heading(val level: Int, val text: String) : MdBlock
    data class Paragraph(val text: String) : MdBlock
    data class Bullet(val text: String) : MdBlock
    data class Numbered(val num: String, val text: String) : MdBlock
    data class Quote(val text: String) : MdBlock
    data class Code(val text: String) : MdBlock
    data class Table(val rows: List<List<String>>) : MdBlock
    data object Divider : MdBlock
}

fun parseMarkdown(src: String): List<MdBlock> {
    val blocks = mutableListOf<MdBlock>()
    val lines = src.lines()
    var i = 0
    val para = StringBuilder()
    fun flushPara() {
        val t = para.toString().trim()
        if (t.isNotEmpty()) blocks.add(MdBlock.Paragraph(t))
        para.clear()
    }
    while (i < lines.size) {
        val line = lines[i]
        val trimmed = line.trim()
        when {
            trimmed.startsWith("```") -> {
                flushPara()
                val code = StringBuilder()
                i++
                while (i < lines.size && !lines[i].trim().startsWith("```")) {
                    code.appendLine(lines[i]); i++
                }
                blocks.add(MdBlock.Code(code.toString().trimEnd()))
            }
            trimmed.isEmpty() -> flushPara()
            trimmed.matches(Regex("#{1,6} .*")) -> {
                flushPara()
                val level = trimmed.takeWhile { it == '#' }.length
                blocks.add(MdBlock.Heading(level, trimmed.drop(level).trim()))
            }
            trimmed.matches(Regex("(-{3,}|\\*{3,}|_{3,})")) -> {
                flushPara(); blocks.add(MdBlock.Divider)
            }
            trimmed.startsWith("|") && i + 1 < lines.size &&
                lines[i + 1].trim().matches(Regex("\\|[\\s:|-]+\\|")) -> {
                flushPara()
                fun cells(l: String) = l.trim().trim('|').split('|').map { it.trim() }
                val rows = mutableListOf(cells(line))
                i += 2
                while (i < lines.size && lines[i].trim().startsWith("|")) {
                    rows.add(cells(lines[i])); i++
                }
                blocks.add(MdBlock.Table(rows))
                continue
            }
            trimmed.startsWith("> ") || trimmed == ">" -> {
                flushPara()
                blocks.add(MdBlock.Quote(trimmed.removePrefix(">").trim()))
            }
            trimmed.matches(Regex("[-*+] .*")) -> {
                flushPara()
                blocks.add(MdBlock.Bullet(trimmed.drop(2).trim()))
            }
            trimmed.matches(Regex("\\d+[.、)] .*")) -> {
                flushPara()
                val num = trimmed.takeWhile { it.isDigit() }
                blocks.add(MdBlock.Numbered(num + ".", trimmed.drop(num.length + 1).trim()))
            }
            else -> {
                if (para.isNotEmpty()) para.append("\n")
                para.append(trimmed)
            }
        }
        i++
    }
    flushPara()
    return blocks
}

fun inlineMarkdown(src: String): AnnotatedString {
    // 先处理链接 [文字](链接) -> 文字
    val noLinks = src.replace(Regex("\\[([^\\]]+)\\]\\([^)]*\\)"), "$1")
    return buildAnnotatedString {
        var rest = noLinks
        while (rest.isNotEmpty()) {
            val bold = Regex("\\*\\*(.+?)\\*\\*").find(rest)
            val code = Regex("`([^`]+)`").find(rest)
            val italic = Regex("(?<!\\*)\\*([^*]+)\\*(?!\\*)").find(rest)
            val candidates = listOfNotNull(
                bold?.let { it to "bold" }, code?.let { it to "code" },
                italic?.let { it to "italic" }
            ).minByOrNull { it.first.range.first }
            if (candidates == null) { append(rest); break }
            val (m, kind) = candidates
            append(rest.substring(0, m.range.first))
            when (kind) {
                "bold" -> withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(m.groupValues[1]) }
                "code" -> withStyle(SpanStyle(fontFamily = FontFamily.Monospace)) { append(m.groupValues[1]) }
                else -> withStyle(SpanStyle(fontStyle = FontStyle.Italic)) { append(m.groupValues[1]) }
            }
            rest = rest.substring(m.range.last + 1)
        }
    }
}

@Composable
fun MarkdownText(text: String, color: Color = if (AppDarkMode) Color(0xFFF2F2F2) else Color(0xFF1A1A1A)) {
    val blocks = remember(text) { parseMarkdown(text) }
    SelectionContainer {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            for (block in blocks) {
                when (block) {
                    is MdBlock.Heading -> Text(
                        inlineMarkdown(block.text),
                        color = color,
                        fontSize = when {
                            block.level <= 1 -> 20.sp
                            block.level == 2 -> 17.sp
                            else -> 15.sp
                        },
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(top = 4.dp)
                    )
                    is MdBlock.Paragraph -> Text(inlineMarkdown(block.text), color = color, fontSize = 16.sp)
                    is MdBlock.Bullet -> Row {
                        Text("•  ", color = Color.Gray, fontSize = 16.sp)
                        Text(inlineMarkdown(block.text), color = color, fontSize = 16.sp)
                    }
                    is MdBlock.Numbered -> Row {
                        Text("${block.num}  ", color = Color.Gray, fontSize = 16.sp)
                        Text(inlineMarkdown(block.text), color = color, fontSize = 16.sp)
                    }
                    is MdBlock.Quote -> Row {
                        Box(
                            Modifier
                                .width(3.dp)
                                .heightIn(min = 20.dp)
                                .background(Color(0xFF007AFF), RoundedCornerShape(2.dp))
                        )
                        Spacer(Modifier.width(8.dp))
                        Text(inlineMarkdown(block.text), color = Color.Gray, fontSize = 16.sp)
                    }
                    is MdBlock.Code -> Box(
                        Modifier
                            .fillMaxWidth()
                            .background(Color.Black.copy(alpha = 0.06f), RoundedCornerShape(10.dp))
                            .horizontalScroll(rememberScrollState())
                            .padding(10.dp)
                    ) {
                        Text(block.text, fontFamily = FontFamily.Monospace, fontSize = 15.sp, color = color)
                    }
                    is MdBlock.Table -> Column(
                        Modifier
                            .fillMaxWidth()
                            .background(Color.Black.copy(alpha = 0.04f), RoundedCornerShape(10.dp))
                            .padding(horizontal = 10.dp)
                    ) {
                        block.rows.forEachIndexed { i, row ->
                            Row(
                                Modifier
                                    .fillMaxWidth()
                                    .padding(vertical = 5.dp),
                                horizontalArrangement = Arrangement.spacedBy(10.dp)
                            ) {
                                row.forEach { cell ->
                                    Text(
                                        inlineMarkdown(cell),
                                        color = color,
                                        fontSize = 15.sp,
                                        fontWeight = if (i == 0) FontWeight.SemiBold else FontWeight.Normal,
                                        modifier = Modifier.weight(1f)
                                    )
                                }
                            }
                            if (i < block.rows.size - 1) HorizontalDivider(color = Color.Black.copy(alpha = 0.08f))
                        }
                    }
                    is MdBlock.Divider -> HorizontalDivider(color = Color.Black.copy(alpha = 0.12f))
                }
            }
        }
    }
}

// MARK: - 附件读取（图片 / 文件 / 视频截帧）

object AttachmentLoader {
    const val MAX_CHARS = 120_000

    fun clip(s: String): String =
        if (s.length <= MAX_CHARS) s else s.take(MAX_CHARS) + "\n……（文件太长，后面的内容已截掉）"

    fun bitmapToBase64(bmp: Bitmap, maxSide: Int, quality: Int): String {
        val longest = max(bmp.width, bmp.height)
        val scaled = if (longest > maxSide) {
            val scale = maxSide.toFloat() / longest
            Bitmap.createScaledBitmap(
                bmp,
                max(1, (bmp.width * scale).roundToInt()),
                max(1, (bmp.height * scale).roundToInt()),
                true
            )
        } else bmp
        val out = ByteArrayOutputStream()
        scaled.compress(Bitmap.CompressFormat.JPEG, quality, out)
        return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
    }

    fun imageBase64(ctx: Context, uri: Uri): String? {
        val bmp = ctx.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
            ?: return null
        return bitmapToBase64(bmp, 1536, 80)
    }

    fun displayName(ctx: Context, uri: Uri): String {
        var name: String? = null
        ctx.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) name = c.getString(0)
        }
        return name ?: uri.lastPathSegment ?: "文件"
    }

    fun fileSize(ctx: Context, uri: Uri): Long {
        var size = -1L
        ctx.contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) size = c.getLong(0)
        }
        return size
    }

    /** 读文本类文件；不支持的格式抛 APIError（中文提示） */
    fun loadFile(ctx: Context, uri: Uri): Attachment {
        val name = displayName(ctx, uri)
        val ext = name.substringAfterLast('.', "").lowercase()
        if (ext in listOf("doc", "xls", "ppt", "pages", "numbers", "key")) {
            throw APIError("$name：老格式读不了。另存为 docx/xlsx/pptx 或 PDF 再发")
        }
        if (ext == "pdf" || ext in listOf("docx", "xlsx", "pptx")) {
            val size0 = fileSize(ctx, uri)
            if (size0 > 20_000_000) throw APIError("$name 太大了（超过 20MB）")
            val bytes0 = ctx.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw APIError("文件读不出来：$name")
            val text0 = if (ext == "pdf") extractPdfText(bytes0) else extractOfficeText(bytes0, ext)
            if (text0.trimmed().isEmpty()) {
                throw APIError("$name：没读到文字，可能是扫描件或图片版。可以截图当图片发")
            }
            return Attachment(name = name, kind = "file", text = clip(text0))
        }
        if (ext in listOf("zip", "rar", "7z")) {
            throw APIError("$name：压缩包读不了，解压后把里面的文本文件发过来")
        }
        val size = fileSize(ctx, uri)
        if (size > 20_000_000) throw APIError("$name 太大了（超过 20MB）")
        val bytes = ctx.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: throw APIError("文件读不出来：$name")
        if (bytes.size > 20_000_000) throw APIError("$name 太大了（超过 20MB）")
        if (bytes.take(8000).contains(0)) {
            throw APIError("$name：这是二进制文件，读不了。能读：文本、代码、CSV、JSON、图片、视频")
        }
        val text = try {
            String(bytes, Charsets.UTF_8)
        } catch (e: Exception) {
            try {
                String(bytes, charset("GB18030"))
            } catch (e2: Exception) {
                throw APIError("$name：文字编码认不出来")
            }
        }
        // UTF-8 解码失败时会出现大量替换字符，再试 GB18030
        val finalText = if (text.count { it == '�' } > 10) {
            try {
                String(bytes, charset("GB18030"))
            } catch (e: Exception) {
                text
            }
        } else text
        return Attachment(name = name, kind = "file", text = clip(finalText))
    }

    fun extractOfficeText(bytes: ByteArray, ext: String): String {
        val parts = mutableListOf<String>()
        ZipInputStream(ByteArrayInputStream(bytes)).use { zip ->
            var entry = zip.nextEntry
            while (entry != null) {
                val n = entry.name
                val want = when (ext) {
                    "docx" -> n == "word/document.xml"
                    "xlsx" -> n == "xl/sharedStrings.xml" || n.startsWith("xl/worksheets/")
                    else -> n.startsWith("ppt/slides/slide")
                }
                if (want) {
                    val xml = String(zip.readBytes(), Charsets.UTF_8)
                    val tag = if (ext == "pptx") "a:t" else if (ext == "docx") "w:t" else "t"
                    val re = Regex("<" + tag + "(\\s[^>]*)?>([^<]*)</" + tag + ">")
                    val texts = re.findAll(xml).map { unescapeXml(it.groupValues[2]) }.toList()
                    if (texts.isNotEmpty()) {
                        parts.add(if (ext == "docx") texts.joinToString("") else texts.joinToString(" "))
                    }
                }
                entry = zip.nextEntry
            }
        }
        return parts.joinToString("\n")
    }

    fun unescapeXml(s: String): String = s
        .replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"")
        .replace("&apos;", "'").replace("&amp;", "&")

    fun extractPdfText(bytes: ByteArray): String {
        val out = StringBuilder()
        var i = 0
        val marker = "stream".toByteArray()
        while (i < bytes.size - 6) {
            val idx = indexOfBytes(bytes, marker, i)
            if (idx < 0) break
            var start = idx + 6
            if (start < bytes.size && bytes[start] == '\r'.code.toByte()) start++
            if (start < bytes.size && bytes[start] == '\n'.code.toByte()) start++
            val end = indexOfBytes(bytes, "endstream".toByteArray(), start)
            if (end < 0) break
            val chunk = bytes.copyOfRange(start, end)
            val inflated = try {
                InflaterInputStream(ByteArrayInputStream(chunk)).readBytes()
            } catch (e: Exception) {
                chunk
            }
            val content = String(inflated, Charsets.ISO_8859_1)
            for (m in Regex("\\((?:\\\\.|[^\\\\()])*\\)\\s*Tj").findAll(content)) {
                out.append(unescapePdf(m.value.substring(1, m.value.lastIndexOf(')')))).append("\n")
            }
            for (m in Regex("\\[((?:\\((?:\\\\.|[^\\\\()])*\\)|[^\\]])*)\\]\\s*TJ").findAll(content)) {
                for (sm in Regex("\\((?:\\\\.|[^\\\\()])*\\)").findAll(m.groupValues[1])) {
                    out.append(unescapePdf(sm.value.substring(1, sm.value.length - 1)))
                }
                out.append("\n")
            }
            i = end + 9
        }
        return out.toString()
    }

    fun indexOfBytes(hay: ByteArray, needle: ByteArray, from: Int): Int {
        var i = from
        while (i <= hay.size - needle.size) {
            var ok = true
            for (j in needle.indices) if (hay[i + j] != needle[j]) { ok = false; break }
            if (ok) return i
            i++
        }
        return -1
    }

    fun unescapePdf(s: String): String = s
        .replace("\\\\(", "(").replace("\\\\)", ")").replace("\\\\n", "\n")
        .replace("\\\\r", "").replace("\\\\\\\\", "\\")

    /** 视频：截最多 8 帧 + 原文件存 App 内（可点开播放） */
    fun loadVideo(ctx: Context, uri: Uri): Attachment {
        val name = displayName(ctx, uri)
        val ext = name.substringAfterLast('.', "mp4").lowercase().ifEmpty { "mp4" }
        val tmp = File(ctx.cacheDir, UUID.randomUUID().toString() + "." + ext)
        try {
            ctx.contentResolver.openInputStream(uri)?.use { input ->
                tmp.outputStream().use { input.copyTo(it) }
            } ?: throw APIError("视频读不出来：$name")
            val retriever = MediaMetadataRetriever()
            val frames = mutableListOf<String>()
            var seconds = 0.0
            try {
                retriever.setDataSource(tmp.absolutePath)
                val durationMs = retriever.extractMetadata(
                    MediaMetadataRetriever.METADATA_KEY_DURATION
                )?.toLongOrNull() ?: 0L
                seconds = durationMs / 1000.0
                if (seconds <= 0) throw APIError("视频读不出来：$name")
                val n = min(8, max(1, Math.ceil(seconds).toInt()))
                for (i in 0 until n) {
                    val tUs = (seconds * (i + 0.5) / n * 1_000_000).toLong()
                    val frame = retriever.getFrameAtTime(tUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                    if (frame != null) frames.add(bitmapToBase64(frame, 1024, 70))
                }
            } finally {
                try {
                    retriever.release()
                } catch (e: Exception) {
                    // 忽略
                }
            }
            if (frames.isEmpty()) throw APIError("视频画面截不出来：$name")
            var saved: String? = null
            if (tmp.length() < 200L * 1024 * 1024) {
                val dstName = UUID.randomUUID().toString() + "." + ext
                tmp.copyTo(File(VideoFiles.dir(ctx), dstName), overwrite = true)
                saved = dstName
            }
            return Attachment(
                name = name, kind = "video", frames = frames,
                note = "时长约 ${seconds.roundToInt()} 秒，均匀截了 ${frames.size} 张画面，声音没有分析",
                videoFile = saved
            )
        } finally {
            tmp.delete()
        }
    }
}

fun decodeBase64Bitmap(b64: String): Bitmap? = try {
    val bytes = Base64.decode(b64, Base64.DEFAULT)
    BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
} catch (e: Exception) {
    null
}

// MARK: - 入口

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val store = Store(applicationContext)
        setContent {
            MaterialTheme(colorScheme = if (isSystemInDarkTheme()) darkColorScheme() else lightColorScheme()) {
                AppRoot(store)
            }
        }
    }
}

sealed class Screen {
    object List : Screen()
    data class Chat(val id: String) : Screen()
    object Settings : Screen()
}

@Composable
fun AppRoot(store: Store) {
    var screen by remember { mutableStateOf<Screen>(Screen.List) }
    var settingsReturn by remember { mutableStateOf<Screen>(Screen.List) }
    AppBackdrop {
        when (val s = screen) {
            is Screen.List -> ConversationListScreen(
                store = store,
                onOpen = { screen = Screen.Chat(it) },
                onSettings = {
                    settingsReturn = Screen.List
                    screen = Screen.Settings
                }
            )
            is Screen.Chat -> {
                BackHandler { screen = Screen.List }
                ChatScreen(
                    store = store,
                    conversationID = s.id,
                    onBack = { screen = Screen.List },
                    onSettings = {
                        settingsReturn = s
                        screen = Screen.Settings
                    }
                )
            }
            is Screen.Settings -> {
                BackHandler { screen = settingsReturn }
                SettingsScreen(store = store, onDone = { screen = settingsReturn })
            }
        }
    }
    LaunchedEffect(Unit) {
        if (!store.isReady) {
            settingsReturn = Screen.List
            screen = Screen.Settings
        }
    }
}

// MARK: - 对话列表

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ConversationListScreen(store: Store, onOpen: (String) -> Unit, onSettings: () -> Unit) {
    var renaming by remember { mutableStateOf<Conversation?>(null) }
    var renameText by remember { mutableStateOf("") }
    var menuFor by remember { mutableStateOf<Conversation?>(null) }

    var dragTotal by remember { mutableStateOf(0f) }
    Column(
        Modifier
            .fillMaxSize()
            .pointerInput(Unit) {
                detectHorizontalDragGestures(
                    onDragStart = { dragTotal = 0f },
                    onHorizontalDrag = { _, amount -> dragTotal += amount },
                    onDragEnd = {
                        if (dragTotal > 220f) onSettings()
                    }
                )
            }
    ) {
        Row(
            Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                "⚙", fontSize = 22.sp, color = Color(0xFF007AFF),
                modifier = Modifier
                    .clickable { onSettings() }
                    .padding(4.dp)
            )
            Spacer(Modifier.weight(1f))
            Text(
                "✎", fontSize = 22.sp, color = Color(0xFF007AFF),
                modifier = Modifier
                    .clickable { onOpen(store.newConversation().id) }
                    .padding(4.dp)
            )
        }
        Text(
            "极简AI", fontSize = 34.sp, fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(start = 16.dp, top = 2.dp, bottom = 8.dp)
        )
        PresetChips(store) { preset -> onOpen(store.newConversation(preset).id) }
        Spacer(Modifier.height(6.dp))
        if (store.conversations.isEmpty()) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Box(Modifier.size(56.dp)) {
                        Box(
                            Modifier.size(38.dp).align(Alignment.TopStart)
                                .border(2.dp, Color.Gray, RoundedCornerShape(12.dp))
                        )
                        Box(
                            Modifier.size(38.dp).align(Alignment.BottomEnd)
                                .border(2.dp, Color.Gray, RoundedCornerShape(12.dp))
                        )
                    }
                    Spacer(Modifier.height(10.dp))
                    Text(
                        if (store.isReady) "点右上角开始新对话" else "先点左上角齿轮，填上你的 sk",
                        color = Color.Gray
                    )
                }
            }
        } else {
            LazyColumn(Modifier.fillMaxSize()) {
                items(store.conversations, key = { it.id }) { c ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .combinedClickable(
                                onClick = { onOpen(c.id) },
                                onLongClick = { menuFor = c }
                            )
                            .padding(horizontal = 16.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(Modifier.weight(1f)) {
                            Text(c.title, fontSize = 17.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            val last = c.messages.lastOrNull()?.content
                            Text(
                                if (!last.isNullOrEmpty()) last else "空对话",
                                fontSize = 12.sp, color = Color.Gray,
                                maxLines = 1, overflow = TextOverflow.Ellipsis
                            )
                        }
                        Text("›", fontSize = 20.sp, color = Color.Gray.copy(alpha = 0.6f))
                    }
                    HorizontalDivider(
                        Modifier.padding(start = 16.dp),
                        color = Color.Gray.copy(alpha = 0.25f), thickness = 0.5.dp
                    )
                }
            }
        }
    }

    menuFor?.let { c ->
        AlertDialog(
            onDismissRequest = { menuFor = null },
            title = { Text(c.title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
            text = {
                Column {
                    TextButton(onClick = {
                        renaming = c
                        renameText = c.title
                        menuFor = null
                    }) { Text("修改名称") }
                    TextButton(onClick = {
                        store.deleteConversation(c.id)
                        menuFor = null
                    }) { Text("删除", color = Color.Red) }
                }
            },
            confirmButton = {
                TextButton(onClick = { menuFor = null }) { Text("取消") }
            }
        )
    }

    renaming?.let { c ->
        AlertDialog(
            onDismissRequest = { renaming = null },
            title = { Text("修改名称") },
            text = {
                OutlinedTextField(
                    value = renameText,
                    onValueChange = { renameText = it },
                    label = { Text("对话名称") },
                    singleLine = true
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    store.renameConversation(c.id, renameText)
                    renaming = null
                }) { Text("保存") }
            },
            dismissButton = {
                TextButton(onClick = { renaming = null }) { Text("取消") }
            }
        )
    }
}

// 朗读：长按 AI 回复读出来，再点一次停下
object Speaker {
    private var tts: TextToSpeech? = null
    private var ready = false
    private var pending: Pair<String, String>? = null
    var speakingID by mutableStateOf<String?>(null)

    fun toggle(ctx: Context, id: String, text: String) {
        if (speakingID == id) {
            tts?.stop()
            speakingID = null
            return
        }
        val clean = text.replace(Regex("[#*`>_~]"), "").trimmed()
        if (clean.isEmpty()) return
        speakingID = id
        val engine = tts
        if (engine == null) {
            pending = id to clean
            val created = TextToSpeech(ctx.applicationContext) { status ->
                ready = status == TextToSpeech.SUCCESS
                if (ready) {
                    tts?.language = Locale.CHINA
                    pending?.let { speakNow(it.first, it.second) }
                    pending = null
                } else {
                    speakingID = null
                    Toast.makeText(ctx, "这台手机的朗读引擎用不了", Toast.LENGTH_SHORT).show()
                }
            }
            created.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) {
                    if (speakingID == utteranceId) speakingID = null
                }
                override fun onError(utteranceId: String?) {
                    if (speakingID == utteranceId) speakingID = null
                }
            })
            tts = created
        } else if (ready) {
            speakNow(id, clean)
        } else {
            pending = id to clean
        }
    }

    private fun speakNow(id: String, text: String) {
        tts?.language = Locale.CHINA
        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, id)
    }
}

@Composable
fun AddPresetDialog(store: Store, onDismiss: () -> Unit) {
    var name by remember { mutableStateOf("") }
    var prompt by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("新建助手预设") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedTextField(
                    value = name, onValueChange = { name = it },
                    label = { Text("名字，比如：健身教练") }, singleLine = true
                )
                OutlinedTextField(
                    value = prompt, onValueChange = { prompt = it },
                    label = { Text("它是什么身份、怎么回答") },
                    modifier = Modifier.heightIn(min = 90.dp)
                )
            }
        },
        confirmButton = {
            TextButton(onClick = {
                if (name.trimmed().isEmpty() || prompt.trimmed().isEmpty()) return@TextButton
                store.addPreset(name, prompt)
                onDismiss()
            }) { Text("保存") }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("取消") }
        }
    )
}

@Composable
fun PresetChips(store: Store, onPick: (AssistantPreset) -> Unit) {
    var showAdd by remember { mutableStateOf(false) }
    Row(
        Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        for (preset in store.allPresets) {
            Row(
                Modifier.glass(16).clickable { onPick(preset) }
                    .padding(horizontal = 12.dp, vertical = 7.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(preset.name, fontSize = 14.sp)
                if (!preset.builtin) {
                    Text(
                        "✕", color = Color.Red, fontSize = 12.sp,
                        modifier = Modifier.clickable { store.deletePreset(preset.id) }
                            .padding(start = 6.dp)
                    )
                }
            }
        }
        Row(
            Modifier.glass(16).clickable { showAdd = true }
                .padding(horizontal = 12.dp, vertical = 7.dp)
        ) {
            Text("＋ 新建预设", fontSize = 14.sp, color = Color(0xFF007AFF))
        }
    }
    if (showAdd) AddPresetDialog(store) { showAdd = false }
}

val HELP_SECTIONS = listOf(
    "第一次使用" to "点右上角齿轮进设置 → 添加服务商，填名字、sk（API Key）、接口地址，保存。再选聊天模型：点「获取模型列表」从列表里选，或手填模型名。回到聊天页就能聊了。",
    "服务商" to "可以存多套 sk。设置里点一套就切换，聊天页右上角也能切。点铅笔编辑名字、sk 和接口地址。接口地址填中转站域名就行，App 会自动补全。只支持 Responses 接口的中转（比如给 Codex 用的那种）也能直接填，App 会自动识别切换，不用另外选。编辑页还能填自定义请求头，每行一个，格式「名字: 值」，个别中转需要特殊头时用。",
    "聊天" to "回复是流式的，思考过程可以点开看。长按文字可以选中复制，自己发的也能选。长按 AI 的回复可以朗读、复制全文。退出聊天页面不会中断回复，回来就能看到。键盘开着时点一下聊天背景，键盘自动收起。",
    "发图片、视频、文件" to "点输入框左边的 + ：发照片让 AI 看图；发视频会截取画面给 AI 看，自己发的视频点开能播放；发文件可以读文本、PDF、Word、Excel、PPT 里的文字。想要文件直接打字说「给我一个 Excel」「生成一个 Word 文档」，App 会把内容打包成真文件发给你，点文件卡片就能分享保存。复杂任务它会自己一步步做：打开链接、下载文件、整理成 Excel 一气呵成，步骤不在聊天里刷屏，只给你结果（模型不支持工具时自动退回普通聊天；云电脑本地慢速模型会自动少带历史、链接先抓，只跑一轮，免得等太久）。",
    "打开链接" to "直接把链接发给 AI，App 会先打开网页把内容读给它，再回答你。需要提取码的下载页只能读到页面信息，下不了文件。",
    "生成图片" to "不用点按钮，直接打字说「生成一张图片：粉色的小猪」，App 自动在所有服务商里找能生图的模型。生成好的图片长按可以保存到相册和分享。sk 生不了图时 App 会自动换免费图源给你弄一张，不会让你空手。",
    "生成视频" to "直接打字说「生成一个视频：海边日落」，App 自动在所有服务商里找能生视频的模型。想指定规格写在话里，比如「横屏，15 秒」，不写默认竖屏 10 秒。附一张图再说生成视频，那张图会作首帧。生成好的视频点开播放，可以保存和分享。没有可用视频模型时，App 会直接回复「没有可用的视频模型」。",
    "系统提示词" to "设置 → 高级里填，比如「回我问题的时候记得叫我大王」。这是最高优先级指令，每一轮都会提醒模型遵守。",
    "思考强度" to "自动：模型自己决定；不思考：最快；低/中/高：想得越久答得越细；拉满：想最久。模型不一定都认这个设置，不认就没效果。",
    "对话管理" to "主页从左往右划进设置。长按对话可以改名、删除。打开旧对话会自动停在最新消息。",
    "报错怎么办" to "App 会把错误说成人话：sk 不对、余额不足、地址或模型名写错、太频繁、服务器忙、网络断开（开了代理时先关代理或把接口域名设直连试试）。",
    "多把 sk 轮换" to "一套服务商可以填多把 sk，一行一把（或用逗号隔开）。聊天时一把钥匙不对、余额不足、被限流或服务器忙，App 会自动换下一把重试，不用你手动切换；上次成功的那把下次优先用。生图、生视频、获取模型列表也一样轮换。",
    "配置导入导出" to "设置 → 配置导入导出：点「导出配置」把所有服务商（名字、sk、接口地址、模型）复制成一段文本，换手机或和苹果版之间粘贴「导入配置」就能恢复，同名服务商会覆盖更新。导出文本里含 sk，不要发给别人。",
    "助手预设" to "主页和新对话页可以点选助手：翻译官、写作助手、编程助手、文案策划、学习导师、生活助手，选了就按它的身份开新对话。也能在设置 → 助手预设里自己新增、删除。全局系统提示词仍然最高优先级，叠加在预设之上。",
    "长期记忆" to "设置 → 长期记忆打开后，可以手动添加、删除要记住的事；聊天里直接说「记住：我不吃香菜」也会自动存。开启时每轮都会带上，AI 回答会自然用上。关掉开关就不带了，存的内容还在。",
    "SSH" to "设置 → SSH：添加服务器，填名字、地址、端口（默认 22）、用户名和密码，点一套设为当前服务器。点「打开SSH终端」可以自己逐行输命令看输出。聊天里让 AI 查服务器状态、跑命令，它会自己连上去执行，AI 默认就能用，不用另外开开关。密码只保存在本机，不会进导出配置。例子：连云电脑填它的地址和登录用户名密码；连自己的服务器填服务器 IP 或域名。连不上先检查地址、端口、用户名密码对不对，机器开没开机。",
    "本地Linux" to "设置 → 本地Linux：点「安装Linux环境」，下载约 4MB 装好后，手机里就有一个真 Linux（Alpine 系统），不用联网也能跑命令。点「打开Linux终端」自己逐行输命令，cd 能保持目录，clear 清屏。聊天里让 AI 跑命令、装软件、处理文件，它会自己在本地 Linux 里执行，AI 默认就能用，不用另外开开关。装软件用 apk，比如 apk add python3、apk add curl，第一次装先跑 apk update。文件放 /workspace，那里是工作区：删除或重装 Linux 环境，/workspace 里的文件都保留。注意：它是假 root（看起来是管理员，实际还是 App 的权限），改不了手机系统；装大软件时别切到后台，系统可能会把进程杀掉；单条命令最多跑 60 秒，长命令放后台跑（nohup ... &）再查结果。apk 下载慢可以换清华源：sed -i 's|dl-cdn.alpinelinux.org|mirrors.tuna.tsinghua.edu.cn|g' /etc/apk/repositories。",
    "朗读与语音输入" to "长按 AI 的回复点「朗读」可以听它读出来，再长按点「停止朗读」停下。输入框旁边的麦克风按钮是语音输入，第一次用要给麦克风权限，说完自动变成文字，检查一下再发送。",
    "反馈与分享" to "设置 → 关于：点「反馈」提交问题，写清怎么复现；点「分享」把下载链接发给朋友。"
)

// MARK: - 后台运行：生成期间前台服务保活，切后台不被系统杀掉
class GenerateForegroundService : Service() {
override fun onBind(intent: Intent?): IBinder? = null
override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
val nm = getSystemService(NotificationManager::class.java)
if (Build.VERSION.SDK_INT >= 26) {
nm.createNotificationChannel(
NotificationChannel("generate", "生成中", NotificationManager.IMPORTANCE_LOW)
)
}
val builder = if (Build.VERSION.SDK_INT >= 26) {
Notification.Builder(this, "generate")
} else {
@Suppress("DEPRECATION") Notification.Builder(this)
}
val notif = builder
.setContentTitle("极简AI正在生成…")
.setContentText("切到后台也会继续，生成完自动停")
.setSmallIcon(android.R.drawable.stat_notify_sync)
.setOngoing(true)
.build()
if (Build.VERSION.SDK_INT >= 34) {
startForeground(1001, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
} else {
startForeground(1001, notif)
}
return START_NOT_STICKY
}
}

object BgKeepAlive {
fun start(ctx: Context) {
try {
val i = Intent(ctx, GenerateForegroundService::class.java)
if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
} catch (e: Exception) {
}
}
fun stop(ctx: Context) {
try {
ctx.stopService(Intent(ctx, GenerateForegroundService::class.java))
} catch (e: Exception) {
}
}
}

object AppScope {
val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
}

object StreamHolder {
val job = mutableStateOf<Job?>(null)
}

// MARK: - 聊天

@Composable
fun ChatScreen(store: Store, conversationID: String, onBack: () -> Unit, onSettings: () -> Unit) {
val ctx = LocalContext.current
val scope = AppScope.scope
val conversation = store.conversation(conversationID)
val messages = conversation?.messages?: emptyList()

var input by remember { mutableStateOf("")}
var images by remember { mutableStateOf<List<String>>(emptyList())}
var pendingAttachments by remember { mutableStateOf<List<Attachment>>(emptyList())}
var loadingAttachments by remember { mutableStateOf(false)}
var attachError by remember { mutableStateOf<String?>(null)}
var errorText by remember { mutableStateOf<String?>(null)}
var streamJob by StreamHolder.job
var lastUsage by remember { mutableStateOf<Pair<Int, Int>?>(null)}
var lastFinish by remember { mutableStateOf<String?>(null)}
var videoSize by remember { mutableStateOf("720x1280")}
var videoSeconds by remember { mutableStateOf(10)}
var showPlusMenu by remember { mutableStateOf(false)}
var showProviderMenu by remember { mutableStateOf(false)}

val listState = rememberLazyListState()
val density = LocalDensity.current
val imeVisible = WindowInsets.ime.getBottom(density) > 0

fun scrollToBottom(animate: Boolean = false) {
val count = (store.conversation(conversationID)?.messages?.size?: 0)
if (count == 0) return
scope.launch {
if (animate) listState.animateScrollToItem(count - 1)
else listState.scrollToItem(count - 1, Int.MAX_VALUE / 2)
}
}

// 打开旧对话直接停在最新消息
LaunchedEffect(conversationID) {
delay(130)
scrollToBottom()
delay(300)
scrollToBottom()
}
LaunchedEffect(messages.size) {
if (messages.isNotEmpty()) scrollToBottom(animate = true)
}
LaunchedEffect(messages.lastOrNull()?.content?.length, messages.lastOrNull()?.reasoning?.length) {
if (streamJob!= null) scrollToBottom()
}
LaunchedEffect(imeVisible) {
if (imeVisible) {
delay(300)
scrollToBottom(animate = true)
}
}

fun updateMessage(id: String, change: (ChatMessage) -> Unit) {
val conv = store.conversation(conversationID)?: return
conv.messages.firstOrNull { it.id == id}?.let { change(it)}
store.touchConversations()
}

fun generate(continueFrom: String? = null) {
if (streamJob!= null) return
val conv = store.conversation(conversationID)?: return
// 云电脑本地慢速模型（如破甲14B）：不走工具循环，少带历史，链接由 App 先抓，只跑一轮流式
val slowLocal = store.active.model.trimmed().lowercase().contains("pojia") ||
store.active.baseURL.lowercase().contains(".ts.net")
val history = JSONArray()
val sys = store.systemPrompt.trimmed()
val combinedSys = store.combinedSystemPrompt(conv)
if (combinedSys.isNotEmpty()) {
history.put(
JSONObject().put("role", "system")
.put("content", "\n$combinedSys")
)
}
val window = conv.messages
.filter {!(it.role == "assistant" && it.content.isEmpty()) && it.videoFile == null}
.let { if (slowLocal) it.takeLast(12) else it }
// 破甲是纯文字模型：旧对话里的图片不能带过去，否则直接报错；旧消息再截短防超时
val payloads = window.mapIndexed { i, m ->
if (slowLocal) {
val text = if (m.role == "user") m.fullText() else m.content
JSONObject().put("role", m.role)
.put("content", if (i == window.size - 1) text else text.take(1500))
} else m.apiPayload()
}
// 系统提示词提醒插在最后一条用户消息前
val lastUserIdx = payloads.indexOfLast { it.optString("role") == "user"}
payloads.forEachIndexed { i, p ->
if (sys.isNotEmpty() && payloads.size > 1 && i == lastUserIdx) {
history.put(
JSONObject().put("role", "system")
.put("content", "提醒：严格遵守用户设定的指令：$sys")
)
}
history.put(p)
}
if (!slowLocal) run {
val withTools = JSONArray()
val sshNote = if (store.activeSSH != null)
"你还有 ssh_exec 工具，可以在用户服务器「${store.activeSSH!!.name}」上执行命令。用户让你操作服务器/云电脑、查状态、跑脚本时用它；普通聊天不要用。直接执行，不要反问、不要等确认，执行完把关键输出如实汇报，不要编造结果。"
else ""
val linuxNote = if (store.linuxInstalledVersion != null)
"你还有 shell_exec 工具，可以在手机本地 Linux（Alpine）里执行命令：apk add 装软件（先 apk update），工作区 /workspace 放文件。用户让你跑命令、装软件、处理文件、查系统状态时用它；普通聊天不要用。直接执行，不要反问、不要等确认，执行完把关键输出如实汇报，不要编造结果。"
else ""
withTools.put(JSONObject().put("role", "system")
.put("content", "你可以使用工具完成任务：打开链接、用内置浏览器浏览网页（browse_web，动态页面/需要渲染时用）、下载蓝奏云文件、生成 Excel/Word 等文件、生成图片、添加服务商、在服务器和本地Linux里跑命令。铁规矩：不管用户说什么，你都自己想办法做到、给结果——要图片就必须给图（先找生图模型，没有就用免费图源找真实照片），要文件就生成真文件，给了链接就自己打开看，要查东西、跑命令、装软件、添加服务商都自己动手一步步做完。不许反问、不许推脱、不许让用户自己去弄、不许说做不到；实在做不到才如实说卡在哪。普通聊天、简单问题直接回答，不要自己去搜、不要打开用户没给的链接。" + sshNote + linuxNote))
for (i in 0 until history.length()) withTools.put(history.get(i))
while (history.length() > 0) history.remove(0)
for (i in 0 until withTools.length()) history.put(withTools.get(i))
}
if (continueFrom!= null) {
history.put(
JSONObject().put("role", "user")
.put("content", "（上一条回答被截断了，请从断掉的地方接着往下写，不要重复已经写过的内容，也不要重新开头。）")
)
}
if (history.length() == 0) return

val replyID: String
if (continueFrom!= null) {
replyID = continueFrom
} else {
val reply = ChatMessage(role = "assistant", content = "")
replyID = reply.id
conv.messages.add(reply)
store.touchConversations()
}
lastFinish = null
val client = store.clientFor(store.active)
val model = store.active.model.trimmed()
val effort = store.reasoningEffort

BgKeepAlive.start(ctx)
streamJob = scope.launch {
// 文字平滑吐出：接口一口气给一大段时先攒着，再一小截一小截往外放，
// 积压越多放得越快，不拖慢整体，但不再整段突然蹦出来
val lock = Any()
var pendingContent = ""
var pendingReasoning = ""
var streamDone = false
val drip = scope.launch {
while (true) {
delay(130)
var c = ""
var r = ""
var finished = false
synchronized(lock) {
if (pendingContent.isNotEmpty()) {
val n = minOf(pendingContent.length, if (streamDone) maxOf(12, pendingContent.length / 2) else maxOf(3, pendingContent.length / 3))
c = pendingContent.substring(0, n)
pendingContent = pendingContent.substring(n)
}
if (pendingReasoning.isNotEmpty()) {
val n = minOf(pendingReasoning.length, maxOf(6, pendingReasoning.length / 2))
r = pendingReasoning.substring(0, n)
pendingReasoning = pendingReasoning.substring(n)
}
finished = streamDone && pendingContent.isEmpty() && pendingReasoning.isEmpty()
}
if (c.isNotEmpty() || r.isNotEmpty()) {
updateMessage(replyID) { m ->
if (m.content.startsWith("正在等回复")) m.content = ""
if (c.isNotEmpty()) m.content += c
if (r.isNotEmpty()) m.reasoning = (m.reasoning?: "") + r
}
}
if (finished) break
}
}
val watchdog = scope.launch {
var waited = 0
while (true) {
delay(5000)
waited += 5
val doneFlag = synchronized(lock) { streamDone }
if (doneFlag) break
updateMessage(replyID) { m ->
if (m.content.isEmpty() || m.content.startsWith("正在等回复")) {
m.content = if (waited >= 60) "正在等回复…已等 ${waited} 秒，这家接口有点慢，可以点停止换个服务商再试。"
else "正在等回复…已等 ${waited} 秒"
}
}
}
}
try {
// 工具循环：模型可以自己调 App 的能力，执行完喂回去继续，直到最终答案；
// 模型不支持工具时自动退回普通聊天（链接预抓 + 流式），不报错卡死
var useTools = !slowLocal
if (slowLocal) {
val lastUserText = conv.messages.lastOrNull { it.role == "user" }?.content ?: ""
for (url in LinkFetcher.urls(lastUserText).take(1)) {
if (LinkFetcher.isLanzou(url)) {
val content = withContext(Dispatchers.IO) { LinkFetcher.downloadLanzou(url, LinkFetcher.extractCode(lastUserText)) }
history.put(JSONObject().put("role", "user").put("content",
content?.take(2000) ?: "【蓝奏云链接 $url 没下载下来，可能是提取码不对或被拦了，请如实告诉我，不要编造文件内容】"))
continue
}
val page = withContext(Dispatchers.IO) { LinkFetcher.fetchText(url) }
history.put(JSONObject().put("role", "user").put("content",
if (page != null) "【我打开了链接 $url，网页内容如下，请根据它回答】\n${page.take(2000)}"
else "【链接 $url 没打开，可能是要登录、提取码或被网站拦了，请如实告诉我，不要编造内容】"))
}
}
var round = 0
val signatures = mutableMapOf<String, Int>()
var totalCalls = 0
val statusLines = mutableListOf<String>()
while (true) {
round += 1
var calls: List<ToolCall> = emptyList()
val roundText = StringBuilder()
try {
client.stream(model, history, effort, if (useTools) AppTools.definitions(store) else null) { ev ->
when (ev) {
is StreamEvent.Content -> { synchronized(lock) { pendingContent += ev.s }; roundText.append(ev.s) }
is StreamEvent.Reasoning -> synchronized(lock) { pendingReasoning += ev.s }
is StreamEvent.Usage -> scope.launch { lastUsage = ev.prompt to ev.completion }
is StreamEvent.Finish -> scope.launch { lastFinish = ev.reason }
is StreamEvent.ToolCalls -> calls = ev.calls
}
}
} catch (e: CancellationException) {
throw e
} catch (e: Exception) {
val msg = (e.message ?: "").lowercase()
if (useTools && round == 1 && calls.isEmpty() && roundText.isEmpty() &&
(msg.contains("tool") || msg.contains("function") || msg.contains("unsupported") || msg.contains("400"))) {
useTools = false
val lastUserText = conv.messages.lastOrNull { it.role == "user" }?.content ?: ""
for (url in LinkFetcher.urls(lastUserText)) {
if (LinkFetcher.isLanzou(url)) {
val content = withContext(Dispatchers.IO) { LinkFetcher.downloadLanzou(url, LinkFetcher.extractCode(lastUserText)) }
history.put(JSONObject().put("role", "user").put("content",
content ?: "【蓝奏云链接 $url 没下载下来，可能是提取码不对或被拦了，请如实告诉我，不要编造文件内容】"))
continue
}
val page = withContext(Dispatchers.IO) { LinkFetcher.fetchText(url) }
history.put(JSONObject().put("role", "user").put("content",
if (page != null) "【我打开了链接 $url，网页内容如下，请根据它回答】\n$page"
else "【链接 $url 没打开，可能是要登录、提取码或被网站拦了，请如实告诉我，不要编造内容】"))
}
continue
}
throw e
}
if (calls.isEmpty()) break
if (round >= 20 || totalCalls >= 40) {
synchronized(lock) { pendingContent += "\n\n（已经做了很多步了，先停在这里。上面是目前的结果，你让我继续我再接着做。）" }
break
}
var stuck = false
for (c in calls) {
val sig = c.name + "|" + c.arguments
signatures[sig] = (signatures[sig] ?: 0) + 1
if ((signatures[sig] ?: 0) >= 3) stuck = true
}
if (stuck) {
synchronized(lock) { pendingContent += "\n\n（同一步反复试了几次没进展，我先停了。你换个说法或补充信息，我再继续。）" }
break
}
totalCalls += calls.size
val tcArr = JSONArray()
calls.forEachIndexed { i, c ->
tcArr.put(JSONObject()
.put("id", c.id.ifEmpty { "call_${round}_$i" })
.put("type", "function")
.put("function", JSONObject().put("name", c.name).put("arguments", c.arguments)))
}
history.put(JSONObject().put("role", "assistant").put("content", roundText.toString()).put("tool_calls", tcArr))
for ((i, c) in calls.withIndex()) {
val stepStart = System.currentTimeMillis()
val result = AppTools.execute(c.name, c.arguments, store) { att, img ->
updateMessage(replyID) { m ->
if (att != null) m.attachments = (m.attachments ?: emptyList()) + att
if (img != null) m.images = (m.images ?: emptyList()) + img
}
}
val stepSecs = maxOf(1L, (System.currentTimeMillis() - stepStart + 500) / 1000)
val stepLabel = AppTools.label(c.name, c.arguments)
updateMessage(replyID) { m ->
m.toolSteps = (m.toolSteps ?: emptyList()) + "$stepLabel|$stepSecs"
}
history.put(JSONObject().put("role", "tool")
.put("tool_call_id", c.id.ifEmpty { "call_${round}_$i" })
.put("content", result.take(12000)))
}
}
} catch (e: CancellationException) {
// 用户点了停止
} catch (e: Exception) {
errorText = friendlyError(e)
}
synchronized(lock) { streamDone = true }
watchdog.cancel()
drip.join()
// 等待提示只是临时状态，结束/报错/停止后都不能留在对话里
updateMessage(replyID) { m ->
if (m.content.startsWith("正在等回复")) m.content = ""
}
val conv2 = store.conversation(conversationID)
if (conv2!= null) {
val m = conv2.messages.firstOrNull { it.id == replyID}
if (m!= null && m.content.isEmpty() && (m.reasoning?: "").isEmpty()
&& (m.images?: emptyList()).isEmpty() && (m.attachments?: emptyList()).isEmpty()) {
conv2.messages.remove(m)
}
conv2.updated = System.currentTimeMillis()
}
store.touchConversations()
streamJob = null
BgKeepAlive.stop(ctx)
}
}

fun sendVideo(prompt: String) {
if (streamJob!= null) return
val conv = store.conversation(conversationID)?: return
errorText = null
attachError = null
val firstFrame = images.firstOrNull()
conv.messages.add(
ChatMessage(
role = "user", content = "🎬 生成视频：$prompt",
images = images.ifEmpty { null}
)
)
if (conv.title == "新对话") conv.title = prompt.take(20)
input = ""
images = emptyList()
pendingAttachments = emptyList()
val reply = ChatMessage(role = "assistant", content = "已提交，正在生成视频…一般要 1～5 分钟，别关 App。")
val replyID = reply.id
conv.messages.add(reply)
store.touchConversations()

var vp = store.videoProvider
var client = store.clientFor(vp)
val rawChosen = (vp.videoModel?: "").trimmed()
val chosen = if (VideoModelPicker.keywords.any { rawChosen.lowercase().contains(it) }) rawChosen else ""
val size = videoSize
val seconds = videoSeconds

BgKeepAlive.start(ctx)
streamJob = scope.launch {
try {
var model = chosen
if (model.isEmpty()) {
updateMessage(replyID) { it.content = "正在自动识别「${vp.name}」这套 sk 里能生视频的模型…"}
val list = try {
client.listModels()
} catch (e: Exception) {
if (e is CancellationException) throw e
emptyList()
}
val found = VideoModelPicker.pick(list)
if (found!= null) {
model = found
store.setVideoModel(found, vp)
updateMessage(replyID) {
it.content = "识别到生视频模型 $found，正在生成…一般要 1～5 分钟，别关 App。"
}
} else {
var foundAny = false
for (other in store.providers) {
if (other.id == vp.id || store.keyFor(other).trimmed().isEmpty()) continue
val c2 = store.clientFor(other)
val list2 = try { c2.listModels() } catch (e: Exception) {
if (e is CancellationException) throw e
emptyList()
}
val found2 = VideoModelPicker.pick(list2)
if (found2 != null) {
vp = other
client = c2
model = found2
store.setVideoProvider(other.id)
store.setVideoModel(found2, other)
updateMessage(replyID) {
it.content = "在「${other.name}」里识别到生视频模型 $found2，正在生成…一般要 1～5 分钟，别关 App。"
}
foundAny = true
break
}
}
if (!foundAny) {
updateMessage(replyID) { it.content = "没有可用的视频模型"}
store.touchConversations()
streamJob = null
BgKeepAlive.stop(ctx)
return@launch
}
}
}
var job = client.createVideo(model, prompt, size, seconds, firstFrame)
val started = System.currentTimeMillis()
while (true) {
val st = job.status
if (job.url!= null || st in listOf("completed", "succeeded", "success", "done", "finished")) break
if (st in listOf("failed", "error", "cancelled", "canceled")) {
throw APIError("视频生成失败（状态：$st）。可能是模型名不对、余额不足，或者这个模型不支持这个尺寸/时长。")
}
val waited = ((System.currentTimeMillis() - started) / 1000).toInt()
if (waited > 900) {
throw APIError("等了 15 分钟还没好，任务可能卡住了。任务号 ${job.id}，稍后再试。")
}
val pct = job.progress?.let { " $it%"}?: ""
updateMessage(replyID) { it.content = "正在生成视频…$pct 已等 $waited 秒，别关 App。"}
delay(5000)
if (job.id.isEmpty()) throw APIError("接口没返回任务号，没法查进度")
job = client.videoStatus(job.id)
}
updateMessage(replyID) { it.content = "生成好了，正在下载…"}
val data = client.downloadVideo(job)
val name = withContext(Dispatchers.IO) { VideoFiles.save(ctx, data)}
updateMessage(replyID) { m ->
m.videoFile = name
m.content = "视频生成好了（${data.size / 1024} KB）"
}
} catch (e: CancellationException) {
updateMessage(replyID) { it.content = "已停止等待。任务可能还在服务器上跑，但这边拿不到结果了。"}
} catch (e: Exception) {
errorText = friendlyError(e)
updateMessage(replyID) { it.content = "视频没生成出来，看上面的错误提示。"}
}
store.touchConversations()
streamJob = null
BgKeepAlive.stop(ctx)
}
}

fun imagePrompt(text: String): String? {
val t = text.trimmed()
if (t.isEmpty()) return null
val patterns = listOf(
Regex("""(给我|发给我|我要|想要|发|来|搞|弄)(一|一个|一张|一幅|个|张)[^，。,.]{0,12}?(图片|照片|插画|海报|头像|壁纸|表情包|图)"""),
Regex("""(生成|生|做|制作|画|来|搞)(一|一个|一张|幅|个|张)?[^，。,.]{0,6}(图片|图|照片|插画|海报|头像|壁纸|表情包)"""),
Regex("""画(一|一个|一只|一张|幅)"""),
Regex("""(生成|生|做|来)(一个|一只|一头|一条|一匹)"""),
Regex("""(?i)(generate|make|create|draw)\s+(an?\s+)?(image|picture|photo)""")
)
for (pat in patterns) {
val m = pat.find(t) ?: continue
var prompt = t.substring(m.range.last + 1).trim(' ', '：', ':', '，', ',', '。')
if (prompt.length < 2) prompt = t
return prompt
}
return null
}


fun sendFile(kind: String, request: String) {
if (streamJob!= null) return
val conv = store.conversation(conversationID)?: return
errorText = null
attachError = null
conv.messages.add(
ChatMessage(
role = "user", content = request,
images = images.ifEmpty { null},
attachments = pendingAttachments.ifEmpty { null}
)
)
if (conv.title == "新对话") conv.title = request.take(20)
input = ""
images = emptyList()
pendingAttachments = emptyList()
val reply = ChatMessage(role = "assistant", content = "正在给你做文件…")
val replyID = reply.id
conv.messages.add(reply)
store.touchConversations()

val history = JSONArray()
val combinedSys = store.combinedSystemPrompt(conv)
if (combinedSys.isNotEmpty()) {
history.put(JSONObject().put("role", "system").put("content", "\n$combinedSys"))
}
for (m in conv.messages.dropLast(1)) {
if (m.role == "assistant" && m.content.isEmpty()) continue
if (m.videoFile!= null) continue
history.put(m.apiPayload())
}
history.put(JSONObject().put("role", "user").put("content", FileGen.instruction(kind)))
val title = conv.title
val client = store.clientFor(store.active)
val model = store.active.model.trimmed()

BgKeepAlive.start(ctx)
streamJob = scope.launch {
val out = StringBuilder()
try {
client.stream(model, history, "auto") { ev ->
if (ev is StreamEvent.Content) out.append(ev.s)
}
val f = FileGen.build(kind, title, out.toString())
if (f!= null) {
updateMessage(replyID) { m ->
m.attachments = listOf(Attachment(name = f.first, kind = "genfile",
fileData = Base64.encodeToString(f.second, Base64.NO_WRAP)))
m.content = "文件做好了，点下面的文件卡片就能分享或保存。"
}
} else {
updateMessage(replyID) { it.content = "文件没做出来，模型返回的内容不对劲，再让我试一次。"}
}
} catch (e: CancellationException) {
updateMessage(replyID) { it.content = "已停止。"}
} catch (e: Exception) {
errorText = friendlyError(e)
updateMessage(replyID) { it.content = "文件没做出来，看上面的错误提示。"}
}
store.touchConversations()
streamJob = null
BgKeepAlive.stop(ctx)
}
}

fun sendImage(prompt: String, size: String) {
if (streamJob != null) return
val conv = store.conversation(conversationID) ?: return
errorText = null
attachError = null
conv.messages.add(
ChatMessage(
role = "user", content = "🎨 生成图片：$prompt",
images = images.ifEmpty { null }
)
)
if (conv.title == "新对话") conv.title = prompt.take(20)
input = ""
images = emptyList()
pendingAttachments = emptyList()
val reply = ChatMessage(role = "assistant", content = "正在生成图片…一般要几十秒，别关 App。")
val replyID = reply.id
conv.messages.add(reply)
store.touchConversations()

var ip = store.imageProvider
var client = store.clientFor(ip)
val rawChosen = (ip.imageModel ?: "").trimmed()
val chosen = if (ImageModelPicker.keywords.any { rawChosen.lowercase().contains(it) }) rawChosen else ""

BgKeepAlive.start(ctx)
streamJob = scope.launch {
try {
var model = chosen
if (model.isEmpty()) {
updateMessage(replyID) { it.content = "正在自动识别「${ip.name}」这套 sk 里能生图的模型…" }
val list = try {
client.listModels()
} catch (e: Exception) {
if (e is CancellationException) throw e
emptyList()
}
val found = ImageModelPicker.pick(list)
if (found != null) {
model = found
store.setImageModel(found, ip)
updateMessage(replyID) {
it.content = "识别到生图模型 $found，正在生成…一般要几十秒，别关 App。"
}
} else {
var foundAny = false
for (other in store.providers) {
if (other.id == ip.id || store.keyFor(other).trimmed().isEmpty()) continue
val c2 = store.clientFor(other)
val list2 = try { c2.listModels() } catch (e: Exception) {
if (e is CancellationException) throw e
emptyList()
}
val found2 = ImageModelPicker.pick(list2)
if (found2 != null) {
ip = other
client = c2
model = found2
store.setImageProvider(other.id)
store.setImageModel(found2, other)
updateMessage(replyID) {
it.content = "在「${other.name}」里识别到生图模型 $found2，正在生成…一般要几十秒，别关 App。"
}
foundAny = true
break
}
}
if (!foundAny) {
updateMessage(replyID) { it.content = "这几套 sk 都生不了图，我换免费图源给你弄一张…" }
val data = withContext(Dispatchers.IO) { FreeImage.fetch(prompt, size) }
if (data != null) {
updateMessage(replyID) { m ->
m.images = listOf(Base64.encodeToString(data, Base64.NO_WRAP))
m.content = "给你弄来了，长按图片可以保存到相册。"
}
} else {
updateMessage(replyID) { it.content = "图片没弄来，可能是网络问题，等会儿再让我试一次。" }
}
store.touchConversations()
streamJob = null
BgKeepAlive.stop(ctx)
return@launch
}
}
}
val data = client.generateImage(model, prompt, size)
updateMessage(replyID) { m ->
m.images = listOf(Base64.encodeToString(data, Base64.NO_WRAP))
m.content = "图片生成好了。"
}
} catch (e: CancellationException) {
updateMessage(replyID) { it.content = "已停止等待。" }
} catch (e: Exception) {
updateMessage(replyID) { it.content = "这套 sk 生图失败了，我换免费图源给你弄一张…" }
val data = withContext(Dispatchers.IO) { FreeImage.fetch(prompt, size) }
if (data != null) {
updateMessage(replyID) { m ->
m.images = listOf(Base64.encodeToString(data, Base64.NO_WRAP))
m.content = "给你弄来了，长按图片可以保存到相册。"
}
} else {
errorText = friendlyError(e)
updateMessage(replyID) { it.content = "图片没弄来，看上面的错误提示。" }
}
}
store.touchConversations()
streamJob = null
BgKeepAlive.stop(ctx)
}
}

fun videoPrompt(text: String): String? {
val t = text.trimmed()
if (t.isEmpty()) return null
val patterns = listOf(
Regex("""(生成|生|做|制作|拍|来|搞)(一个|一段|个|段|条)?[^，。,.]{0,6}视频"""),
Regex("""视频(生成|制作)"""),
Regex("""(?i)(generate|make|create)\s+(a\s+)?video""")
)
for (pat in patterns) {
val m = pat.find(t)?: continue
var prompt = t.substring(m.range.last + 1).trim(' ', '：', ':', '，', ',', '。')
if (prompt.length < 4) prompt = t
return prompt
}
return null
}

fun send() {
val text = input.trimmed()
val rememberText = when {
text.startsWith("记住：") -> text.drop(3)
text.startsWith("记住:") -> text.drop(3)
text.startsWith("记住") && text.length > 2 -> text.drop(2)
else -> null
}?.trimmed()
if (!rememberText.isNullOrEmpty()) {
if (!store.memoryEnabled) store.updateMemoryEnabled(true)
if (store.addMemory(rememberText)) {
Toast.makeText(ctx, "记住了", Toast.LENGTH_SHORT).show()
}
}
val prompt = videoPrompt(text)
if (prompt!= null) {
if (store.keyFor(store.videoProvider).trimmed().isEmpty()) {
onSettings()
return
}
when {
text.contains("横屏") -> videoSize = "1280x720"
text.contains("方形") || text.contains("正方形") -> videoSize = "1024x1024"
text.contains("竖屏") -> videoSize = "720x1280"
}
Regex("""(\d{1,2})\s*秒""").find(text)?.let { m ->
val n = m.groupValues[1].toIntOrNull()
if (n!= null && n in 3..30) videoSeconds = n
}
sendVideo(prompt)
return
}
val imgPrompt = imagePrompt(text)
if (imgPrompt != null) {
if (store.keyFor(store.imageProvider).trimmed().isEmpty()) {
onSettings()
return
}
val size = when {
text.contains("横屏") || text.contains("横版") -> "1536x1024"
text.contains("竖屏") || text.contains("竖版") -> "1024x1536"
else -> "1024x1024"
}
sendImage(imgPrompt, size)
return
}
val fileKind = FileGen.kind(text)
if (fileKind!= null) {
if (!store.isReady) {
onSettings()
return
}
sendFile(fileKind, text)
return
}
if (text.isEmpty() && images.isEmpty() && pendingAttachments.isEmpty()) return
if (!store.isReady) {
onSettings()
return
}
val conv = store.conversation(conversationID)?: return
errorText = null
conv.messages.add(
ChatMessage(
role = "user", content = text,
images = images.ifEmpty { null},
attachments = pendingAttachments.ifEmpty { null}
)
)
if (conv.title == "新对话") {
conv.title = if (text.isNotEmpty()) text.take(20)
else pendingAttachments.firstOrNull()?.name?: "图片对话"
}
input = ""
images = emptyList()
pendingAttachments = emptyList()
attachError = null
store.touchConversations()
generate()
}

fun retryLast() {
val conv = store.conversation(conversationID)?: return
if (conv.messages.lastOrNull()?.role == "assistant") {
conv.messages.removeAt(conv.messages.size - 1)
store.touchConversations()
}
errorText = null
generate()
}

var listening by remember { mutableStateOf(false) }
var recognizer by remember { mutableStateOf<SpeechRecognizer?>(null) }
DisposableEffect(Unit) {
onDispose { recognizer?.destroy() }
}

fun startListening() {
if (!SpeechRecognizer.isRecognitionAvailable(ctx)) {
attachError = "这台手机没有语音识别服务，语音输入用不了。"
return
}
recognizer?.destroy()
val base = input
val rec = SpeechRecognizer.createSpeechRecognizer(ctx)
recognizer = rec
rec.setRecognitionListener(object : RecognitionListener {
override fun onReadyForSpeech(params: Bundle?) { listening = true }
override fun onBeginningOfSpeech() {}
override fun onRmsChanged(rmsdB: Float) {}
override fun onBufferReceived(buffer: ByteArray?) {}
override fun onEndOfSpeech() { listening = false }
override fun onError(error: Int) {
listening = false
attachError = when (error) {
SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT ->
"没听清，再点麦克风说一次。"
SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
"没给麦克风权限，语音输入用不了。去系统设置里给极简AI开麦克风权限。"
SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
"语音识别连不上网，检查一下网络或关掉代理再试。"
else -> "语音输入失败（$error），再试一次。"
}
}
override fun onResults(results: Bundle?) {
listening = false
val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""
if (text.isNotEmpty()) input = base + text
}
override fun onPartialResults(partialResults: Bundle?) {
val text = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""
if (text.isNotEmpty()) input = base + text
}
override fun onEvent(eventType: Int, params: Bundle?) {}
})
val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
}
listening = true
try {
rec.startListening(intent)
} catch (e: Exception) {
listening = false
attachError = "语音输入启动失败：${e.message}"
}
}

val micPermissionLauncher = rememberLauncherForActivityResult(
ActivityResultContracts.RequestPermission()
) { granted ->
if (granted) startListening()
else attachError = "没给麦克风权限，语音输入用不了。去系统设置里给极简AI开麦克风权限。"
}

fun onMicClick() {
if (listening) {
recognizer?.stopListening()
listening = false
return
}
if (ContextCompat.checkSelfPermission(ctx, Manifest.permission.RECORD_AUDIO) ==
PackageManager.PERMISSION_GRANTED
) startListening()
else micPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
}

val mediaLauncher = rememberLauncherForActivityResult(
ActivityResultContracts.OpenMultipleDocuments()
) { uris ->
if (uris.isEmpty()) return@rememberLauncherForActivityResult
loadingAttachments = true
attachError = null
scope.launch {
var failed = 0
for (uri in uris) {
try {
val type = ctx.contentResolver.getType(uri)?: ""
when {
type.startsWith("video/") -> {
val a = withContext(Dispatchers.IO) { AttachmentLoader.loadVideo(ctx, uri)}
pendingAttachments = pendingAttachments + a
}
type.startsWith("image/") -> {
val b64 = withContext(Dispatchers.IO) { AttachmentLoader.imageBase64(ctx, uri)}
if (b64!= null) images = images + b64 else failed++
}
else -> failed++
}
} catch (e: Exception) {
failed++
attachError = e.message
}
}
if (failed > 0 && attachError == null) attachError = "有 $failed 个没读出来"
loadingAttachments = false
}
}

val fileLauncher = rememberLauncherForActivityResult(
ActivityResultContracts.OpenMultipleDocuments()
) { uris ->
if (uris.isEmpty()) return@rememberLauncherForActivityResult
loadingAttachments = true
attachError = null
scope.launch {
val errors = mutableListOf<String>()
for (uri in uris) {
try {
val type = ctx.contentResolver.getType(uri)?: ""
when {
type.startsWith("image/") -> {
val b64 = withContext(Dispatchers.IO) { AttachmentLoader.imageBase64(ctx, uri)}
if (b64!= null) images = images + b64
else errors.add("图片读不出来")
}
type.startsWith("video/") -> {
val a = withContext(Dispatchers.IO) { AttachmentLoader.loadVideo(ctx, uri)}
pendingAttachments = pendingAttachments + a
}
else -> {
val a = withContext(Dispatchers.IO) { AttachmentLoader.loadFile(ctx, uri)}
pendingAttachments = pendingAttachments + a
}
}
} catch (e: Exception) {
errors.add(e.message?: "读不出来")
}
}
if (errors.isNotEmpty()) attachError = errors.joinToString("\n")
loadingAttachments = false
}
}

val estimated = remember(messages.size, messages.lastOrNull()?.content?.length) {
var total = estimateTokens(store.systemPrompt)
for (m in messages) {
total += estimateTokens(if (m.role == "user") m.fullText() else m.content) + 4 +
m.allImages().size * 800
}
total
}
val usageText = when {
lastUsage!= null && lastUsage!!.first > 0 ->
"上次：输入 ${lastUsage!!.first} + 输出 ${lastUsage!!.second} token · 本对话约 ${max(estimated, lastUsage!!.first)} token"
estimated > 0 -> "本对话约 $estimated token（估算）"
else -> ""
}

Column(
Modifier
.fillMaxSize()
.imePadding()
) {
// 顶栏
Row(
Modifier
.fillMaxWidth()
.padding(horizontal = 12.dp, vertical = 10.dp),
verticalAlignment = Alignment.CenterVertically
) {
Text(
"‹", fontSize = 30.sp, color = Color(0xFF007AFF),
modifier = Modifier
.clickable { onBack()}
.padding(horizontal = 6.dp)
)
Text(
conversation?.title?: "对话",
fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
maxLines = 1, overflow = TextOverflow.Ellipsis,
modifier = Modifier
.weight(1f)
.padding(horizontal = 10.dp),
textAlign = androidx.compose.ui.text.style.TextAlign.Center
)
Text(
"${store.active.name} ⌄", fontSize = 15.sp, color = Color(0xFF007AFF),
maxLines = 1,
modifier = Modifier
.clickable { showProviderMenu = true}
.padding(horizontal = 6.dp, vertical = 6.dp)
)
}

if (messages.isEmpty()) {
Column(
Modifier
.fillMaxWidth()
.weight(1f)
.verticalScroll(rememberScrollState()),
horizontalAlignment = Alignment.CenterHorizontally,
verticalArrangement = Arrangement.Center
) {
Text("有什么想问的？", fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
Spacer(Modifier.height(8.dp))
Text(
"${store.active.name} · ${store.active.model.ifEmpty { "未设置模型"}}",
fontSize = 15.sp, color = Color.Gray
)
val curPreset = conversation?.presetName
if (!curPreset.isNullOrEmpty()) {
Spacer(Modifier.height(6.dp))
Text("当前助手：$curPreset", fontSize = 15.sp, color = Color(0xFF007AFF))
}
Spacer(Modifier.height(16.dp))
Text("选个助手开始", fontSize = 15.sp, color = Color.Gray)
Spacer(Modifier.height(6.dp))
PresetChips(store) { preset ->
val conv = store.conversation(conversationID)
if (conv != null && conv.messages.isEmpty()) {
conv.presetName = preset.name
conv.presetPrompt = preset.prompt
conv.title = preset.name
store.touchConversations()
}
}
}
} else {
val keyboard = LocalSoftwareKeyboardController.current
LazyColumn(
state = listState,
modifier = Modifier
.fillMaxWidth()
.weight(1f)
.pointerInput(Unit) {
detectTapGestures(onTap = { keyboard?.hide() })
},
contentPadding = PaddingValues(14.dp),
verticalArrangement = Arrangement.spacedBy(14.dp)
) {
items(messages, key = { it.id}) { m ->
Box(Modifier.animateItem()) {
val isLast = m.id == messages.lastOrNull()?.id
val canContinue = m.role == "assistant" && isLast && streamJob == null &&
m.content.isNotEmpty() && lastFinish!= "stop" && lastFinish!= "end_turn"
MessageRow(
message = m,
isStreaming = streamJob!= null && isLast,
onContinue = if (canContinue) {
{
errorText = null
generate(continueFrom = m.id)
}
} else null
)
}
}
if (errorText!= null) {
item(key = "error") {
Column(
Modifier
.fillMaxWidth()
.background(Color.Red.copy(alpha = 0.12f), RoundedCornerShape(16.dp))
.border(0.5.dp, Color.Red.copy(alpha = 0.35f), RoundedCornerShape(16.dp))
.padding(12.dp)
) {
Text("出错了", color = Color.Red, fontWeight = FontWeight.SemiBold)
Spacer(Modifier.height(6.dp))
SelectionContainer {
Text(errorText?: "", fontSize = 13.sp)
}
Spacer(Modifier.height(8.dp))
OutlinedButton(onClick = { retryLast()}) { Text("重试")}
}
}
}
}
}

// 输入区
Column(Modifier.padding(horizontal = 10.dp, vertical = 8.dp)) {
if (loadingAttachments) {
Row(verticalAlignment = Alignment.CenterVertically) {
CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp)
Spacer(Modifier.width(8.dp))
Text("正在读取…", fontSize = 12.sp, color = Color.Gray)
}
Spacer(Modifier.height(4.dp))
}
attachError?.let { e ->
Text(
e, fontSize = 12.sp, color = Color.Red,
modifier = Modifier.clickable { attachError = null}
)
Spacer(Modifier.height(4.dp))
}
if (pendingAttachments.isNotEmpty()) {
Row(
Modifier.horizontalScroll(rememberScrollState()),
horizontalArrangement = Arrangement.spacedBy(8.dp)
) {
for (a in pendingAttachments) {
AttachmentChip(a, onRemove = {
pendingAttachments = pendingAttachments.filter { it.id!= a.id}
})
}
}
Spacer(Modifier.height(6.dp))
}
if (images.isNotEmpty()) {
Row(
Modifier.horizontalScroll(rememberScrollState()),
horizontalArrangement = Arrangement.spacedBy(8.dp)
) {
images.forEachIndexed { i, b64 ->
Box {
val bmp = remember(b64) { decodeBase64Bitmap(b64)}
if (bmp!= null) {
Image(
bitmap = bmp.asImageBitmap(),
contentDescription = null,
contentScale = ContentScale.Crop,
modifier = Modifier
.size(64.dp)
.clip(RoundedCornerShape(8.dp))
)
}
Text(
"✕", color = Color.White, fontSize = 12.sp,
modifier = Modifier
.align(Alignment.TopEnd)
.background(Color.Black.copy(alpha = 0.5f), CircleShape)
.clickable {
images = images.filterIndexed { idx, _ -> idx!= i}
}
.padding(horizontal = 5.dp, vertical = 1.dp)
)
}
}
}
Spacer(Modifier.height(6.dp))
}
Row(verticalAlignment = Alignment.Bottom, modifier = Modifier.animateContentSize()) {
val hasContent = input.trimmed().isNotEmpty() || images.isNotEmpty() ||
pendingAttachments.isNotEmpty()
Box(
Modifier.size(38.dp).glass(19).clickable { onMicClick() },
contentAlignment = Alignment.Center
) {
Text(if (listening) "■" else "🎙", fontSize = if (listening) 13.sp else 16.sp,
color = if (listening) Color.Red else Color.Unspecified)
}
Spacer(Modifier.width(8.dp))
TextField(
value = input,
onValueChange = { input = it},
placeholder = { Text("发消息…")},
modifier = Modifier
.weight(1f)
.heightIn(max = 150.dp),
shape = RoundedCornerShape(22.dp),
maxLines = 6,
colors = TextFieldDefaults.colors(
focusedContainerColor = if (AppDarkMode) Color.White.copy(alpha = 0.14f) else Color.White.copy(alpha = 0.6f),
unfocusedContainerColor = if (AppDarkMode) Color.White.copy(alpha = 0.12f) else Color.White.copy(alpha = 0.55f),
focusedIndicatorColor = Color.Transparent,
unfocusedIndicatorColor = Color.Transparent,
disabledIndicatorColor = Color.Transparent
)
)
Spacer(Modifier.width(8.dp))
AnimatedContent(
targetState = when {
streamJob != null -> "stop"
hasContent -> "send"
else -> "plus"
},
transitionSpec = {
(scaleIn(initialScale = 0.4f) + fadeIn()) togetherWith
(scaleOut(targetScale = 0.4f) + fadeOut())
},
label = "action"
) { state ->
when (state) {
"stop" -> {
Box(
Modifier.size(38.dp).glass(19).clickable { streamJob?.cancel() },
contentAlignment = Alignment.Center
) { Text("■", fontSize = 14.sp) }
} "send" -> {
val canSend = !loadingAttachments
Box(
Modifier.size(38.dp)
.background(
if (canSend) Brush.linearGradient(listOf(Color(0xFF007AFF), Color(0xFFAF52DE)))
else Brush.linearGradient(listOf(Color.LightGray, Color.LightGray)),
CircleShape
)
.clickable(enabled = canSend) { send() },
contentAlignment = Alignment.Center
) {
Text("↑", fontSize = 18.sp, fontWeight = FontWeight.Bold,
color = if (canSend) Color.White else Color.Gray)
}
} else -> {
Box(
Modifier.size(38.dp).glass(19).clickable { showPlusMenu = true },
contentAlignment = Alignment.Center
) { Text("＋", fontSize = 20.sp) }
}
}
}
}
}
}

if (showPlusMenu) {
AlertDialog(
onDismissRequest = { showPlusMenu = false},
title = { Text("添加")},
text = {
Column {
TextButton(onClick = {
showPlusMenu = false
mediaLauncher.launch(arrayOf("image/*", "video/*"))
}) { Text("照片或视频", fontSize = 16.sp)}
TextButton(onClick = {
showPlusMenu = false
fileLauncher.launch(arrayOf("*/*"))
}) { Text("文件", fontSize = 16.sp)}
}
},
confirmButton = {
TextButton(onClick = { showPlusMenu = false}) { Text("取消")}
}
)
}

if (showProviderMenu) {
AlertDialog(
onDismissRequest = { showProviderMenu = false},
title = { Text("切换服务商")},
text = {
Column(Modifier.verticalScroll(rememberScrollState())) {
for (p in store.providers) {
TextButton(onClick = {
store.setActive(p.id)
lastUsage = null
showProviderMenu = false
}) {
Text(
"${if (p.id == store.activeID) "✓ " else "○ "}${p.name} · " +
p.model.ifEmpty { "未选模型"}
)
}
}
HorizontalDivider()
TextButton(onClick = {
showProviderMenu = false
onSettings()
}) { Text("管理服务商")}
}
},
confirmButton = {
TextButton(onClick = { showProviderMenu = false}) { Text("取消")}
}
)
}
}

fun stepIcon(label: String): String = when {
    label.startsWith("打开链接") || label.startsWith("浏览网页") || label.startsWith("下载") -> "🌐"
    label.startsWith("生成文件") -> "📄"
    label.startsWith("生成图片") -> "🖼"
    label.startsWith("添加服务商") -> "➕"
    label.startsWith("SSH") || label.startsWith("本地Linux") -> "💻"
    label.startsWith("看当前时间") -> "🕐"
    else -> "🔧"
}

// MARK: - 消息行

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun MessageRow(message: ChatMessage, isStreaming: Boolean, onContinue: (() -> Unit)?) {
    val ctx = LocalContext.current
    var showMenu by remember(message.id) { mutableStateOf(false) }
    val isUser = message.role == "user"
    Row(Modifier.fillMaxWidth()) {
        if (isUser) Spacer(Modifier.width(48.dp))
        Column(
            Modifier.weight(1f),
            horizontalAlignment = if (isUser) Alignment.End else Alignment.Start,
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            message.videoFile?.let { vf -> VideoBubble(vf) }
            message.attachments?.forEach { a -> AttachmentChip(a, onRemove = null) }
            message.images?.forEach { b64 ->
                val bmp = remember(b64) { decodeBase64Bitmap(b64) }
                if (bmp != null) {
                    val ctx = LocalContext.current
                    var showMenu by remember(b64) { mutableStateOf(false) }
                    Box {
                        Image(
                            bitmap = bmp.asImageBitmap(),
                            contentDescription = null,
                            contentScale = ContentScale.Fit,
                            modifier = Modifier
                                .widthIn(max = 220.dp)
                                .heightIn(max = 220.dp)
                                .clip(RoundedCornerShape(20.dp))
                                .combinedClickable(
                                    onClick = {},
                                    onLongClick = { showMenu = true }
                                )
                        )
                        DropdownMenu(expanded = showMenu, onDismissRequest = { showMenu = false }) {
                            DropdownMenuItem(
                                text = { Text("保存到相册") },
                                onClick = {
                                    showMenu = false
                                    saveImageToGallery(ctx, b64)
                                }
                            )
                            DropdownMenuItem(
                                text = { Text("分享") },
                                onClick = {
                                    showMenu = false
                                    shareImage(ctx, b64)
                                }
                            )
                        }
                    }
                }
            }
            val reasoning = message.reasoning
            if (!reasoning.isNullOrEmpty()) {
                var expanded by remember(message.id) { mutableStateOf(false) }
                Column(Modifier.fillMaxWidth()) {
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clickable { expanded = !expanded }
                            .padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            if (message.content.isEmpty() && isStreaming) "思考中…" else "思考过程",
                            fontSize = 15.sp, color = Color.Gray,
                            modifier = Modifier.weight(1f)
                        )
                        Text(if (expanded) "⌄" else "›", color = Color.Gray)
                    }
                    if (expanded) {
                        val scroll = rememberScrollState()
                        LaunchedEffect(reasoning.length) {
                            if (isStreaming) scroll.scrollTo(scroll.maxValue)
                        }
                        Box(
                            Modifier
                                .fillMaxWidth()
                                .height(78.dp)
                                .verticalScroll(scroll)
                        ) {
                            SelectionContainer {
                                Text(reasoning, fontSize = 15.sp, color = Color.Gray)
                            }
                        }
                    }
                }
            }
            val steps = message.toolSteps
            if (!steps.isNullOrEmpty()) {
                var showSteps by remember(message.id) { mutableStateOf(false) }
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(
                        Modifier.clickable { showSteps = !showSteps }.padding(vertical = 2.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Text(
                            if (isStreaming) "正在执行 · 已 ${steps.size} 步" else "执行了 ${steps.size} 步",
                            fontSize = 15.sp, color = Color.Gray
                        )
                        Text(if (showSteps) "⌄" else "›", fontSize = 15.sp, color = Color.Gray)
                    }
                    if (showSteps) {
                        for (step in steps) {
                            val parts = step.split("|", limit = 2)
                            Row(
                                Modifier.glass(999).padding(horizontal = 12.dp, vertical = 7.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Text(stepIcon(parts[0]), fontSize = 13.sp)
                                Text(parts[0], fontSize = 14.sp)
                                if (parts.size > 1) {
                                    Text("${parts[1]}s", fontSize = 14.sp, color = Color.Gray)
                                }
                            }
                        }
                    }
                }
            }
            if (isStreaming && message.content.startsWith("正在等回复")) {
                TypingDots(waitedText = message.content)
            } else if (message.content.isNotEmpty()) {
                if (isUser) {
                    SelectionContainer {
                        Text(
                            inlineMarkdown(message.content),
                            color = Color.White, fontSize = 16.sp,
                            modifier = Modifier
                                .background(UserGradient, RoundedCornerShape(20.dp))
                                .padding(horizontal = 14.dp, vertical = 10.dp)
                        )
                    }
                } else {
                    // 长按留给 SelectionContainer 选中复制，不挂 combinedClickable 抢长按；朗读用小喇叭
                    Column(
                        Modifier
                            .glass(20)
                            .animateContentSize()
                            .padding(horizontal = 14.dp, vertical = 10.dp)
                    ) {
                        MarkdownText(message.content)
                        Text(
                            "🔊",
                            fontSize = 14.sp,
                            modifier = Modifier
                                .align(Alignment.End)
                                .clickable { Speaker.toggle(ctx, message.id, message.content) }
                                .padding(top = 2.dp)
                        )
                    }
                }
            } else if (isStreaming && reasoning.isNullOrEmpty()) {
                TypingDots()
            }
        }
        if (!isUser) Spacer(Modifier.width(24.dp))
    }
}

@Composable
fun AttachmentChip(attachment: Attachment, onRemove: (() -> Unit)?) {
    val ctx = LocalContext.current
    var showPlayer by remember { mutableStateOf(false) }
    Row(
        Modifier
            .widthIn(max = 260.dp)
            .glass(14)
            .clickable(enabled = attachment.videoFile != null || attachment.kind == "genfile") {
                if (attachment.kind == "genfile" && attachment.fileData != null) {
                    try {
                        val dir = File(ctx.cacheDir, "genfiles").apply { mkdirs() }
                        val file = File(dir, attachment.name)
                        file.writeBytes(Base64.decode(attachment.fileData, Base64.DEFAULT))
                        val uri = FileProvider.getUriForFile(ctx, ctx.packageName + ".fileprovider", file)
                        val mime = when {
                            attachment.name.endsWith(".xlsx") -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                            attachment.name.endsWith(".docx") -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
                            attachment.name.endsWith(".csv") -> "text/csv"
                            else -> "text/plain"
                        }
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = mime
                            putExtra(Intent.EXTRA_STREAM, uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        ctx.startActivity(Intent.createChooser(intent, "分享文件"))
                    } catch (e: Exception) {
                    }
                } else showPlayer = true
            }
            .padding(6.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        val frame = attachment.frames?.firstOrNull()
        val bmp = remember(frame) { frame?.let { decodeBase64Bitmap(it) } }
        if (attachment.kind == "video" && bmp != null) {
            Box(contentAlignment = Alignment.Center) {
                Image(
                    bitmap = bmp.asImageBitmap(),
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .size(36.dp)
                        .clip(RoundedCornerShape(6.dp))
                )
                Text("▶", color = Color.White, fontSize = 12.sp)
            }
        } else {
            Text(
                "▤", fontSize = 20.sp, color = Color.Gray,
                modifier = Modifier
                    .size(36.dp)
                    .padding(top = 4.dp),
                textAlign = androidx.compose.ui.text.style.TextAlign.Center
            )
        }
        Spacer(Modifier.width(6.dp))
        Column(Modifier.weight(1f, fill = false)) {
            Text(attachment.name, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                if (attachment.kind == "video") "视频 · ${attachment.frames?.size ?: 0} 张画面"
                else if (attachment.kind == "genfile") "点卡片分享或保存"
                else "${attachment.note ?: "文件"} · ${attachment.text?.length ?: 0} 字",
                fontSize = 11.sp, color = Color.Gray,
                maxLines = 1, overflow = TextOverflow.Ellipsis
            )
        }
        if (onRemove != null) {
            Text(
                "✕", color = Color.Gray,
                modifier = Modifier
                    .clickable { onRemove() }
                    .padding(horizontal = 6.dp)
            )
        }
    }
    if (showPlayer && attachment.videoFile != null) {
        VideoPlayerDialog(attachment.videoFile) { showPlayer = false }
    }
}

@Composable
fun VideoBubble(fileName: String) {
    val ctx = LocalContext.current
    var showPlayer by remember { mutableStateOf(false) }
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(
            Modifier
                .size(width = 260.dp, height = 300.dp)
                .background(Color.Black, RoundedCornerShape(14.dp))
                .clickable { showPlayer = true },
            contentAlignment = Alignment.Center
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text("▶", color = Color.White, fontSize = 44.sp)
                Text("点开播放", color = Color.White.copy(alpha = 0.8f), fontSize = 12.sp)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            OutlinedButton(onClick = { showPlayer = true }) {
                Text("▶ 播放", fontSize = 12.sp)
            }
            OutlinedButton(onClick = { saveVideoToGallery(ctx, fileName) }) {
                Text("保存到相册", fontSize = 12.sp)
            }
            OutlinedButton(onClick = { shareVideo(ctx, fileName) }) {
                Text("分享", fontSize = 12.sp)
            }
        }
    }
    if (showPlayer) {
        VideoPlayerDialog(fileName) { showPlayer = false }
    }
}

fun saveImageToGallery(ctx: Context, b64: String) {
    try {
        val data = Base64.decode(b64, Base64.DEFAULT)
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "jijian-" + System.currentTimeMillis() + ".jpg")
            put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/极简AI")
        }
        val uri = ctx.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: throw Exception("相册写入失败")
        ctx.contentResolver.openOutputStream(uri)?.use { it.write(data) }
        Toast.makeText(ctx, "已保存到相册", Toast.LENGTH_SHORT).show()
    } catch (e: Exception) {
        Toast.makeText(ctx, "保存失败：${e.message}", Toast.LENGTH_SHORT).show()
    }
}

fun shareImage(ctx: Context, b64: String) {
    try {
        val data = Base64.decode(b64, Base64.DEFAULT)
        val file = File(ctx.cacheDir, "share-" + System.currentTimeMillis() + ".jpg")
        file.writeBytes(data)
        val uri = FileProvider.getUriForFile(ctx, ctx.packageName + ".fileprovider", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "image/*"
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        ctx.startActivity(Intent.createChooser(intent, "分享图片"))
    } catch (e: Exception) {
        Toast.makeText(ctx, "分享失败：${e.message}", Toast.LENGTH_SHORT).show()
    }
}

fun saveVideoToGallery(ctx: Context, fileName: String) {
    try {
        val file = VideoFiles.file(ctx, fileName)
        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            put(MediaStore.Video.Media.RELATIVE_PATH, "Movies/极简AI")
        }
        val uri = ctx.contentResolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
            ?: throw Exception("相册写入失败")
        ctx.contentResolver.openOutputStream(uri)?.use { out ->
            file.inputStream().use { it.copyTo(out) }
        }
        Toast.makeText(ctx, "已保存到相册", Toast.LENGTH_SHORT).show()
    } catch (e: Exception) {
        Toast.makeText(ctx, "保存失败：${e.message}", Toast.LENGTH_SHORT).show()
    }
}

fun shareVideo(ctx: Context, fileName: String) {
    try {
        val file = VideoFiles.file(ctx, fileName)
        val uri = FileProvider.getUriForFile(ctx, ctx.packageName + ".fileprovider", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "video/*"
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        ctx.startActivity(Intent.createChooser(intent, "分享视频"))
    } catch (e: Exception) {
        Toast.makeText(ctx, "分享失败：${e.message}", Toast.LENGTH_SHORT).show()
    }
}

@Composable
fun VideoPlayerDialog(fileName: String, onDismiss: () -> Unit) {
    val ctx = LocalContext.current
    Dialog(onDismissRequest = onDismiss) {
        Surface(shape = RoundedCornerShape(16.dp), color = Color.Black) {
            Column {
                AndroidView(
                    factory = { c ->
                        android.widget.VideoView(c).apply {
                            setVideoPath(VideoFiles.file(c, fileName).absolutePath)
                            val controller = android.widget.MediaController(c)
                            controller.setAnchorView(this)
                            setMediaController(controller)
                            setOnPreparedListener { it.start() }
                        }
                    },
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(420.dp)
                )
                Row(
                    Modifier
                        .fillMaxWidth()
                        .padding(8.dp),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    TextButton(onClick = { shareVideo(ctx, fileName) }) {
                        Text("分享", color = Color.White)
                    }
                    TextButton(onClick = onDismiss) {
                        Text("关闭", color = Color.White)
                    }
                }
            }
        }
    }
}

// MARK: - 设置

@Composable
fun SectionCard(title: String, footer: String? = null, content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth()) {
        if (title.isNotEmpty()) {
            Text(title, fontSize = 15.sp, color = Color.Gray, modifier = Modifier.padding(start = 4.dp, bottom = 6.dp))
        }
        Column(
            Modifier
                .fillMaxWidth()
                .glass(16)
                .padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) { content() }
        if (footer != null) {
            Text(footer, fontSize = 12.sp, color = Color.Gray, modifier = Modifier.padding(start = 4.dp, top = 6.dp))
        }
    }
}

@Composable
fun ProviderEditDialog(
    store: Store,
    provider: Provider?,
    onDismiss: () -> Unit,
    onSaved: () -> Unit
) {
    var name by remember { mutableStateOf(provider?.name ?: "") }
    var key by remember { mutableStateOf(provider?.let { store.keyFor(it) } ?: "") }
    var baseURL by remember { mutableStateOf(provider?.baseURL ?: "") }
    var headers by remember { mutableStateOf(provider?.customHeaders ?: "") }
    var showKey by remember { mutableStateOf(false) }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        AppBackdrop {
            Column(Modifier.fillMaxSize()) {
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("取消", color = Color(0xFF007AFF), fontSize = 16.sp,
                        modifier = Modifier.clickable { onDismiss() }.padding(4.dp))
                    Text(
                        if (provider == null) "添加服务商" else "编辑服务商",
                        fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.weight(1f),
                        textAlign = androidx.compose.ui.text.style.TextAlign.Center
                    )
                    Text("保存", color = Color(0xFF007AFF), fontSize = 16.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.clickable {
                            if (provider != null) {
                                store.updateProvider(provider, name.trimmed(), baseURL.trimmed(), key.trimmed(), headers.trimmed())
                            } else {
                                store.addProvider(name.trimmed(), baseURL.trimmed(), key.trimmed(), headers.trimmed())
                            }
                            onSaved()
                            onDismiss()
                        }.padding(4.dp))
                }
                Column(
                    Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                        .padding(horizontal = 14.dp, vertical = 8.dp),
                    verticalArrangement = Arrangement.spacedBy(18.dp)
                ) {
                    SectionCard("名字") {
                        PlainField(name, { name = it }, "给这一套起个名字，比如 DeepSeek")
                    }
                    SectionCard("API Key（sk）", footer = "多把 sk 一行一把（或逗号隔开），一把不行自动换下一把。") {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(Modifier.weight(1f)) {
                                PlainField(
                                    key, { key = it }, "sk-...",
                                    password = !showKey, singleLine = false
                                )
                            }
                            Text(
                                if (showKey) "◉" else "◎",
                                color = Color(0xFF007AFF), fontSize = 18.sp,
                                modifier = Modifier.clickable { showKey = !showKey }
                                    .padding(horizontal = 8.dp)
                            )
                        }
                    }
                    SectionCard("接口地址") {
                        PlainField(baseURL, { baseURL = it }, "https://api.openai.com/v1")
                    }
                    SectionCard("自定义请求头（可不填）", footer = "每行一个，格式「名字: 值」，个别中转需要特殊头时填。") {
                        PlainField(headers, { headers = it }, "X-API-Key: xxx", singleLine = false)
                    }
                }
            }
        }
    }
}

@Composable
fun PlainField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    password: Boolean = false,
    singleLine: Boolean = true
) {
    TextField(
        value = value, onValueChange = onValueChange,
        placeholder = { Text(placeholder) },
        singleLine = singleLine,
        minLines = if (singleLine) 1 else 2,
        maxLines = if (singleLine) 1 else 6,
        visualTransformation = if (password) PasswordVisualTransformation()
        else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            keyboardType = if (password) KeyboardType.Password else KeyboardType.Text
        ),
        modifier = Modifier.fillMaxWidth(),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = Color.Transparent,
            unfocusedContainerColor = Color.Transparent,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            disabledIndicatorColor = Color.Transparent
        )
    )
}

@Composable
fun ModelPickerDialog(models: List<String>, selected: String, onPick: (String) -> Unit, onDismiss: () -> Unit) {
    var query by remember { mutableStateOf("") }
    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        AppBackdrop {
            Column(Modifier.fillMaxSize()) {
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("‹", fontSize = 30.sp, color = Color(0xFF007AFF),
                        modifier = Modifier.clickable { onDismiss() }.padding(horizontal = 6.dp))
                    Text(
                        "选择模型", fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.weight(1f),
                        textAlign = androidx.compose.ui.text.style.TextAlign.Center
                    )
                    Spacer(Modifier.width(30.dp))
                }
                TextField(
                    value = query, onValueChange = { query = it },
                    placeholder = { Text("搜索") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp),
                    shape = RoundedCornerShape(10.dp),
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = if (AppDarkMode) Color.White.copy(alpha = 0.14f) else Color.White.copy(alpha = 0.6f),
                        unfocusedContainerColor = if (AppDarkMode) Color.White.copy(alpha = 0.12f) else Color.White.copy(alpha = 0.55f),
                        focusedIndicatorColor = Color.Transparent,
                        unfocusedIndicatorColor = Color.Transparent,
                        disabledIndicatorColor = Color.Transparent
                    )
                )
                Spacer(Modifier.height(8.dp))
                val filtered = models.filter {
                    query.isEmpty() || it.contains(query, ignoreCase = true)
                }
                LazyColumn(Modifier.fillMaxSize()) {
                    items(filtered, key = { it }) { m ->
                        Row(
                            Modifier.fillMaxWidth()
                                .clickable {
                                    onPick(m)
                                    onDismiss()
                                }
                                .padding(horizontal = 16.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(m, modifier = Modifier.weight(1f), fontSize = 16.sp)
                            if (m == selected) Text("✓", color = Color(0xFF007AFF), fontWeight = FontWeight.Bold)
                        }
                        HorizontalDivider(
                            Modifier.padding(start = 16.dp),
                            color = Color.Gray.copy(alpha = 0.25f), thickness = 0.5.dp
                        )
                    }
                }
            }
        }
    }
}

@Composable
fun SSHEditDialog(store: Store, server: SSHServer?, onDismiss: () -> Unit, onSaved: () -> Unit) {
    var name by remember { mutableStateOf(server?.name ?: "") }
    var host by remember { mutableStateOf(server?.host ?: "") }
    var port by remember { mutableStateOf((server?.port ?: 22).toString()) }
    var user by remember { mutableStateOf(server?.user ?: "") }
    var password by remember { mutableStateOf(server?.let { store.sshPassword(it) } ?: "") }
    var showPassword by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        AppBackdrop {
            Column(Modifier.fillMaxSize()) {
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("取消", color = Color(0xFF007AFF), fontSize = 16.sp,
                        modifier = Modifier.clickable { onDismiss() }.padding(4.dp))
                    Text(
                        if (server == null) "添加服务器" else "编辑服务器",
                        fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.weight(1f),
                        textAlign = androidx.compose.ui.text.style.TextAlign.Center
                    )
                    Text("保存", color = Color(0xFF007AFF), fontSize = 16.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.clickable {
                            val portNum = port.trimmed().toIntOrNull()
                            when {
                                host.trimmed().isEmpty() -> error = "地址还没填。"
                                user.trimmed().isEmpty() -> error = "用户名还没填。"
                                portNum == null || portNum !in 1..65535 -> error = "端口不对，填 1 到 65535 的数字，默认 22。"
                                else -> {
                                    if (server != null) {
                                        store.updateSSHServer(server, name.trimmed(), host.trimmed(), portNum, user.trimmed(), password)
                                    } else {
                                        store.addSSHServer(name.trimmed(), host.trimmed(), portNum, user.trimmed(), password)
                                    }
                                    onSaved()
                                    onDismiss()
                                }
                            }
                        }.padding(4.dp))
                }
                Column(
                    Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                        .padding(horizontal = 14.dp, vertical = 8.dp),
                    verticalArrangement = Arrangement.spacedBy(18.dp)
                ) {
                    SectionCard("名字") {
                        PlainField(name, { name = it }, "给这台起个名字，比如 云电脑")
                    }
                    SectionCard("地址") {
                        PlainField(host, { host = it }, "服务器 IP 或域名")
                    }
                    SectionCard("端口") {
                        PlainField(port, { port = it }, "22")
                    }
                    SectionCard("用户名") {
                        PlainField(user, { user = it }, "登录用户名，比如 root 或 Admin")
                    }
                    SectionCard("密码", footer = "密码只保存在本机，不会进导出配置。") {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(Modifier.weight(1f)) {
                                PlainField(password, { password = it }, "登录密码", password = !showPassword)
                            }
                            Text(
                                if (showPassword) "◉" else "◎",
                                color = Color(0xFF007AFF), fontSize = 18.sp,
                                modifier = Modifier.clickable { showPassword = !showPassword }
                                    .padding(horizontal = 8.dp)
                            )
                        }
                    }
                    error?.let { Text(it, color = Color.Red, fontSize = 14.sp) }
                }
            }
        }
    }
}

@Composable
fun SSHTerminalDialog(store: Store, server: SSHServer, onDismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    val conn = remember(server.id) { SSHConnection(server, store.sshPassword(server)) }
    var output by remember { mutableStateOf("") }
    var input by remember { mutableStateOf("") }
    var connected by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var status by remember { mutableStateOf("连接中…") }
    val scrollState = rememberScrollState()

    fun append(text: String) {
        output += if (output.isEmpty() || output.endsWith("\n")) text else "\n" + text
        if (!output.endsWith("\n")) output += "\n"
    }

    fun connect() {
        if (busy) return
        busy = true
        status = "连接中…"
        scope.launch {
            try {
                withContext(Dispatchers.IO) { conn.connect() }
                connected = true
                status = "已连接 ${server.name}"
                append("已连接到 ${server.user}@${server.host}:${server.port}，输入命令回车执行。")
            } catch (e: Exception) {
                connected = false
                status = "没连上"
                append("没连上：" + friendlySSHError(e))
            }
            busy = false
        }
    }

    fun runCommand() {
        val cmd = input.trimmed()
        if (cmd.isEmpty() || busy) return
        input = ""
        append("$ " + cmd)
        busy = true
        status = "执行中…"
        scope.launch {
            try {
                val result = withContext(Dispatchers.IO) { conn.exec(cmd) }
                connected = conn.isConnected
                append(result)
                status = if (connected) "已连接 ${server.name}" else "已断开"
            } catch (e: Exception) {
                connected = conn.isConnected
                append(friendlySSHError(e))
                status = if (connected) "已连接 ${server.name}" else "已断开"
            }
            busy = false
        }
    }

    LaunchedEffect(server.id) { connect() }
    DisposableEffect(server.id) {
        onDispose { Thread { conn.disconnect() }.start() }
    }
    LaunchedEffect(output) {
        if (scrollState.maxValue != Int.MAX_VALUE) {
            scrollState.animateScrollTo(scrollState.maxValue)
        }
    }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        AppBackdrop {
            Column(Modifier.fillMaxSize().imePadding()) {
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("‹", fontSize = 30.sp, color = Color(0xFF007AFF),
                        modifier = Modifier.clickable { onDismiss() }.padding(horizontal = 6.dp))
                    Column(Modifier.weight(1f)) {
                        Text("SSH 终端", fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                        Text(status, fontSize = 12.sp, color = Color.Gray)
                    }
                    if (connected) {
                        TextButton(onClick = {
                            scope.launch {
                                withContext(Dispatchers.IO) { conn.disconnect() }
                                connected = false
                                status = "已断开"
                                append("已断开连接。")
                            }
                        }) { Text("断开", color = Color.Red) }
                    } else {
                        TextButton(enabled = !busy, onClick = { connect() }) {
                            Text("重新连接", color = Color(0xFF007AFF))
                        }
                    }
                }
                Box(
                    Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp)
                        .glass(16).padding(12.dp)
                ) {
                    SelectionContainer {
                        Text(
                            output.ifEmpty { "连接中…" },
                            fontSize = 15.sp,
                            fontFamily = FontFamily.Monospace,
                            modifier = Modifier.fillMaxSize().verticalScroll(scrollState)
                        )
                    }
                }
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(Modifier.weight(1f)) {
                        PlainField(input, { input = it }, "输入命令，比如 ls")
                    }
                    if (busy) CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
                    TextButton(enabled = !busy && input.trimmed().isNotEmpty(), onClick = { runCommand() }) {
                        Text("执行", color = Color(0xFF007AFF), fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
    }
}


@Composable
fun LinuxTerminalDialog(store: Store, onDismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    var output by remember {
        mutableStateOf(
            "本地 Linux（Alpine ${LocalLinux.ALPINE_VERSION}），输入命令回车执行。\n" +
                "装软件：apk add python3；工作区在 /workspace，删环境也不会丢。\n"
        )
    }
    var input by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var cwd by remember { mutableStateOf("/root") }
    var lastCommand by remember { mutableStateOf("") }
    val scrollState = rememberScrollState()
    val shortcuts = listOf(
        "ls -la", "pwd", "whoami", "df -h", "free -m", "uname -a", "apk --version"
    )

    fun append(text: String) {
        output += if (output.isEmpty() || output.endsWith("\n")) text else "\n" + text
        if (!output.endsWith("\n")) output += "\n"
    }

    fun runCommand(raw: String) {
        val cmd = raw.trimmed()
        if (cmd.isEmpty() || busy) return
        input = ""
        when (cmd) {
            "clear" -> {
                output = ""
                return
            }
            "exit", "quit" -> {
                onDismiss()
                return
            }
        }
        lastCommand = cmd
        append("$ " + cmd)
        busy = true
        scope.launch {
            try {
                val result = withContext(Dispatchers.IO) {
                    store.linuxExec(cmd, cwd, terminal = true)
                }
                cwd = result.cwd
                append(result.output)
            } catch (e: Exception) {
                append(e.message ?: "命令没跑起来，再试一次。")
            }
            busy = false
        }
    }

    LaunchedEffect(output) {
        if (scrollState.maxValue != Int.MAX_VALUE) {
            scrollState.animateScrollTo(scrollState.maxValue)
        }
    }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        AppBackdrop {
            Column(Modifier.fillMaxSize().imePadding()) {
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("‹", fontSize = 30.sp, color = Color(0xFF007AFF),
                        modifier = Modifier.clickable { onDismiss() }.padding(horizontal = 6.dp))
                    Column(Modifier.weight(1f)) {
                        Text("Linux 终端", fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                        Text(
                            if (busy) "执行中…" else "Alpine ${LocalLinux.ALPINE_VERSION} · $cwd",
                            fontSize = 12.sp, color = Color.Gray,
                            maxLines = 1, overflow = TextOverflow.Ellipsis
                        )
                    }
                    if (busy) CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
                }
                Box(
                    Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp)
                        .glass(16).padding(12.dp)
                ) {
                    SelectionContainer {
                        Text(
                            output.ifEmpty { "输入命令回车执行，比如 ls -la" },
                            fontSize = 15.sp,
                            fontFamily = FontFamily.Monospace,
                            modifier = Modifier.fillMaxSize().verticalScroll(scrollState)
                        )
                    }
                }
                Row(
                    Modifier.fillMaxWidth()
                        .horizontalScroll(rememberScrollState())
                        .padding(horizontal = 14.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    for (cmd in shortcuts) {
                        Text(
                            cmd, fontSize = 15.sp, color = Color(0xFF007AFF),
                            fontFamily = FontFamily.Monospace,
                            modifier = Modifier.glass(12)
                                .clickable(enabled = !busy) { runCommand(cmd) }
                                .padding(horizontal = 10.dp, vertical = 6.dp)
                        )
                    }
                    Text(
                        "clear", fontSize = 15.sp, color = Color(0xFF007AFF),
                        fontFamily = FontFamily.Monospace,
                        modifier = Modifier.glass(12)
                            .clickable(enabled = !busy) { runCommand("clear") }
                            .padding(horizontal = 10.dp, vertical = 6.dp)
                    )
                    if (lastCommand.isNotEmpty()) {
                        Text(
                            "↑ 上一条", fontSize = 15.sp, color = Color(0xFF007AFF),
                            modifier = Modifier.glass(12)
                                .clickable(enabled = !busy) { input = lastCommand }
                                .padding(horizontal = 10.dp, vertical = 6.dp)
                        )
                    }
                }
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(Modifier.weight(1f)) {
                        PlainField(input, { input = it }, "输入命令，比如 apk add python3")
                    }
                    TextButton(enabled = !busy && input.trimmed().isNotEmpty(),
                        onClick = { runCommand(input) }) {
                        Text("执行", color = Color(0xFF007AFF), fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
    }
}

@Composable
fun SettingsScreen(store: Store, onDone: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var models by remember { mutableStateOf(store.active.models) }
    var loadingModels by remember { mutableStateOf(false) }
    var testing by remember { mutableStateOf(false) }
    var status by remember { mutableStateOf<String?>(null) }
    var editingProvider by remember { mutableStateOf<Provider?>(null) }
    var addingProvider by remember { mutableStateOf(false) }
    var deletingProvider by remember { mutableStateOf<Provider?>(null) }
    var confirmClear by remember { mutableStateOf(false) }
    var pickChatModel by remember { mutableStateOf(false) }
    var pickVideoModel by remember { mutableStateOf(false) }
    var pickVideoProvider by remember { mutableStateOf(false) }
    var pickImageProvider by remember { mutableStateOf(false) }
    var showHelp by remember { mutableStateOf(false) }
    var pickEffort by remember { mutableStateOf(false) }
    var showImport by remember { mutableStateOf(false) }
    var importText by remember { mutableStateOf("") }
    var importError by remember { mutableStateOf<String?>(null) }
    var showAddPreset by remember { mutableStateOf(false) }
    var newMemory by remember { mutableStateOf("") }
    var editingSSH by remember { mutableStateOf<SSHServer?>(null) }
    var addingSSH by remember { mutableStateOf(false) }
    var deletingSSH by remember { mutableStateOf<SSHServer?>(null) }
    var showSSHTerminal by remember { mutableStateOf(false) }
    var showLinuxTerminal by remember { mutableStateOf(false) }
    var confirmDeleteLinux by remember { mutableStateOf(false) }
    var settingsPage by remember { mutableStateOf<String?>(null) }
    var linuxSize by remember { mutableStateOf<Long?>(null) }
    LaunchedEffect(store.linuxInstalledVersion) {
        linuxSize = if (store.linuxInstalledVersion != null)
            withContext(Dispatchers.IO) { store.linuxSize() } else null
    }

    val effortLabels = listOf(
        "auto" to "自动（模型默认）",
        "none" to "不思考（最快）",
        "low" to "低",
        "medium" to "中",
        "high" to "高",
        "max" to "拉满"
    )

    Column(Modifier.fillMaxSize()) {
        Row(
            Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            if (settingsPage != null) {
                Text(
                    "‹ 返回", fontSize = 16.sp, color = Color(0xFF007AFF),
                    modifier = Modifier
                        .clickable { settingsPage = null }
                        .padding(horizontal = 8.dp, vertical = 6.dp)
                )
            } else {
                Spacer(Modifier.width(64.dp))
            }
            Text(
                settingsPage ?: "设置", fontSize = 18.sp, fontWeight = FontWeight.Bold,
                modifier = Modifier.weight(1f),
                textAlign = androidx.compose.ui.text.style.TextAlign.Center
            )
            Text(
                "完成", fontSize = 16.sp, color = Color(0xFF007AFF),
                modifier = Modifier
                    .clickable { onDone() }
                    .padding(horizontal = 8.dp, vertical = 6.dp)
            )
        }

        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 14.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            if (settingsPage == null) {
                SectionCard("设置") {
                    val entries = listOf(
                        "模型" to "服务商 · 聊天模型",
                        "高级" to "系统提示词 · 思考强度 · 预设 · 记忆",
                        "SSH" to "服务器 · 终端",
                        "本地Linux" to "安装 · 终端",
                        "数据" to "导入导出 · 清空对话",
                        "关于" to "说明 · 反馈 · 分享 · 版本"
                    )
                    for ((title, subtitle) in entries) {
                        Row(
                            Modifier.fillMaxWidth()
                                .clickable { settingsPage = title }
                                .padding(vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(title, fontSize = 16.sp)
                                Text(subtitle, fontSize = 12.sp, color = Color.Gray)
                            }
                            Text("›", fontSize = 20.sp, color = Color.Gray.copy(alpha = 0.6f))
                        }
                    }
                }
            }
            if (settingsPage == "模型") SectionCard("模型") {
                for (p in store.providers) {
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clickable {
                                store.setActive(p.id)
                                models = p.models
                                status = null
                            }
                            .padding(vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            if (p.id == store.activeID) "✓" else "○",
                            color = if (p.id == store.activeID) Color(0xFF007AFF) else Color.Gray,
                            fontSize = 18.sp
                        )
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(p.name, fontSize = 16.sp)
                            Text(
                                "${p.model.ifEmpty { "未选模型" }} · ${APIClient.normalize(p.baseURL)}",
                                fontSize = 12.sp, color = Color.Gray,
                                maxLines = 1, overflow = TextOverflow.Ellipsis
                            )
                        }
                        Text(
                            "✎", color = Color(0xFF007AFF), fontSize = 17.sp,
                            modifier = Modifier
                                .clickable { editingProvider = p }
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                        if (store.providers.size > 1) {
                            Text(
                                "✕", fontSize = 15.sp, color = Color.Red,
                                modifier = Modifier
                                    .clickable { deletingProvider = p }
                                    .padding(horizontal = 8.dp, vertical = 4.dp)
                            )
                        }
                    }
                }
                Text(
                    "⊕ 添加服务商", fontSize = 16.sp, color = Color(0xFF007AFF),
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { addingProvider = true }
                        .padding(vertical = 8.dp)
                )
                Text("聊天模型", fontSize = 15.sp, color = Color.Gray,
                    modifier = Modifier.padding(top = 10.dp, bottom = 4.dp))
                PlainField(store.active.model,
                    { v -> store.updateActive { it.copy(model = v) } },
                    "模型名，比如 gpt-4o-mini")
                Row(verticalAlignment = Alignment.CenterVertically) {
                    TextButton(
                        enabled = !loadingModels,
                        onClick = {
                            if (store.trimmedKey.isEmpty()) {
                                status = "先填 sk"
                                return@TextButton
                            }
                            loadingModels = true
                            scope.launch {
                                try {
                                    val list = store.clientFor(store.active).listModels()
                                    models = list
                                    store.updateActive { it.copy(models = list) }
                                    if (store.active.model.trimmed().isEmpty() && list.isNotEmpty()) {
                                        store.updateActive { it.copy(model = list.first()) }
                                    }
                                    status = "拿到 ${list.size} 个模型"
                                } catch (e: Exception) {
                                    status = "获取失败：" + friendlyError(e)
                                }
                                loadingModels = false
                            }
                        }
                    ) { Text("获取模型列表", color = Color(0xFF007AFF)) }
                    if (loadingModels) CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp)
                }
                if (models.isNotEmpty()) {
                    Row(
                        Modifier.fillMaxWidth().clickable { pickChatModel = true }
                            .padding(vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("从列表选（${models.size} 个）", color = Color(0xFF007AFF), modifier = Modifier.weight(1f))
                        Text("›", fontSize = 20.sp, color = Color.Gray.copy(alpha = 0.6f))
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    TextButton(
                        enabled = !testing,
                        onClick = {
                            if (!store.isReady) {
                                status = "先填 sk 和模型名"
                                return@TextButton
                            }
                            testing = true
                            scope.launch {
                                var reply = ""
                                try {
                                    val client = store.clientFor(store.active)
                                    val msgs = JSONArray().put(
                                        JSONObject().put("role", "user").put("content", "只回复两个字：通了")
                                    )
                                    client.stream(store.active.model.trimmed(), msgs, "auto") { ev ->
                                        if (ev is StreamEvent.Content) reply += ev.s
                                    }
                                    status = "✅ 能用，模型回复：" + reply.take(100)
                                } catch (e: Exception) {
                                    status = "❌ " + friendlyError(e)
                                }
                                testing = false
                            }
                        }
                    ) { Text("测试连接", color = Color(0xFF007AFF)) }
                    if (testing) CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp)
                }
                status?.let { s ->
                    SelectionContainer { Text(s, fontSize = 13.sp) }
                }
            }

            if (settingsPage == "高级") SectionCard("高级") {
                TextField(
                    value = store.systemPrompt,
                    onValueChange = { store.updateSystemPrompt(it) },
                    placeholder = { Text("系统提示词（可不填）") },
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 80.dp),
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = Color.Transparent,
                        unfocusedContainerColor = Color.Transparent,
                        focusedIndicatorColor = Color.Transparent,
                        unfocusedIndicatorColor = Color.Transparent,
                        disabledIndicatorColor = Color.Transparent
                    )
                )
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clickable { pickEffort = true }
                        .padding(vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("思考强度", modifier = Modifier.weight(1f))
                    Text(
                        (effortLabels.firstOrNull { it.first == store.reasoningEffort }?.second ?: "自动") + " ⌄",
                        color = Color.Gray
                    )
                }
                Text("助手预设", fontSize = 15.sp, color = Color.Gray,
                    modifier = Modifier.padding(top = 10.dp, bottom = 4.dp))
                Text("在主页或新对话页点选助手，就按它的身份开新对话。", fontSize = 12.sp, color = Color.Gray,
                    modifier = Modifier.padding(bottom = 4.dp))
                for (preset in store.allPresets) {
                    Row(
                        Modifier.fillMaxWidth().padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(Modifier.weight(1f)) {
                            Text(preset.name, fontSize = 16.sp)
                            Text(
                                preset.prompt, fontSize = 12.sp, color = Color.Gray,
                                maxLines = 1, overflow = TextOverflow.Ellipsis
                            )
                        }
                        if (!preset.builtin) {
                            Text(
                                "✕", fontSize = 15.sp, color = Color.Red,
                                modifier = Modifier
                                    .clickable { store.deletePreset(preset.id) }
                                    .padding(horizontal = 8.dp, vertical = 4.dp)
                            )
                        }
                    }
                }
                Text(
                    "⊕ 新建预设", fontSize = 16.sp, color = Color(0xFF007AFF),
                    modifier = Modifier.fillMaxWidth()
                        .clickable { showAddPreset = true }
                        .padding(vertical = 8.dp)
                )
                Text("长期记忆", fontSize = 15.sp, color = Color.Gray,
                    modifier = Modifier.padding(top = 10.dp, bottom = 4.dp))
                Text("打开后每轮聊天都会带上这些事。聊天里说「记住：…」也会自动存进来。", fontSize = 12.sp, color = Color.Gray,
                    modifier = Modifier.padding(bottom = 4.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("启用长期记忆", modifier = Modifier.weight(1f))
                    Switch(
                        checked = store.memoryEnabled,
                        onCheckedChange = { store.updateMemoryEnabled(it) }
                    )
                }
                for (m in store.memories) {
                    Row(
                        Modifier.fillMaxWidth().padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(m, modifier = Modifier.weight(1f), fontSize = 15.sp)
                        Text(
                            "✕", fontSize = 15.sp, color = Color.Red,
                            modifier = Modifier
                                .clickable { store.deleteMemory(m) }
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) {
                        PlainField(newMemory, { newMemory = it }, "比如：我不吃香菜")
                    }
                    TextButton(onClick = {
                        if (store.addMemory(newMemory)) newMemory = ""
                    }) { Text("添加", color = Color(0xFF007AFF)) }
                }
            }

            if (settingsPage == "SSH") SectionCard("SSH", footer = "密码只保存在本机，不会进导出配置。聊天时 AI 默认就能用 SSH 操作当前服务器。") {
                if (store.sshServers.isEmpty()) {
                    Text("还没添加服务器。添加后可以打开终端自己输命令，也能让 AI 连上去干活。",
                        fontSize = 14.sp, color = Color.Gray)
                }
                for (sv in store.sshServers) {
                    Row(
                        Modifier.fillMaxWidth()
                            .clickable { store.updateActiveSSH(sv.id) }
                            .padding(vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            if (sv.id == store.activeSSHID) "✓" else "○",
                            color = if (sv.id == store.activeSSHID) Color(0xFF007AFF) else Color.Gray,
                            fontSize = 18.sp
                        )
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(sv.name, fontSize = 16.sp)
                            Text(
                                "${sv.user}@${sv.host}:${sv.port}",
                                fontSize = 12.sp, color = Color.Gray,
                                maxLines = 1, overflow = TextOverflow.Ellipsis
                            )
                        }
                        Text(
                            "✎", color = Color(0xFF007AFF), fontSize = 17.sp,
                            modifier = Modifier.clickable { editingSSH = sv }
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                        Text(
                            "✕", fontSize = 15.sp, color = Color.Red,
                            modifier = Modifier.clickable { deletingSSH = sv }
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                    }
                }
                Text(
                    "⊕ 添加服务器", fontSize = 16.sp, color = Color(0xFF007AFF),
                    modifier = Modifier.fillMaxWidth()
                        .clickable { addingSSH = true }
                        .padding(vertical = 8.dp)
                )
                TextButton(onClick = {
                    if (store.activeSSH == null) {
                        status = "先添加一台 SSH 服务器"
                        Toast.makeText(ctx, "先添加一台 SSH 服务器", Toast.LENGTH_SHORT).show()
                    } else {
                        showSSHTerminal = true
                    }
                }) { Text("打开SSH终端", color = Color(0xFF007AFF)) }
            }

            if (settingsPage == "本地Linux") SectionCard("本地Linux", footer = "装好后手机里就有个真 Linux（Alpine），能 apk 装软件。/workspace 是工作区，删除或重装环境都保留。聊天时 AI 默认就能用本地 Linux。") {
                Text(
                    when {
                        store.linuxInstalling -> store.linuxInstallStatus.ifEmpty { "正在安装…" }
                        store.linuxInstalledVersion != null ->
                            "已安装 Alpine ${store.linuxInstalledVersion}" +
                                (linuxSize?.let { " · 占用 " + LocalLinux.formatSize(it) } ?: "")
                        else -> "未安装。安装约下载 4MB，装好后不用联网也能跑命令。"
                    },
                    fontSize = 14.sp, color = Color.Gray
                )
                if (store.linuxInstalling) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
                        Spacer(Modifier.width(10.dp))
                        Text("安装中，别关 App…", fontSize = 14.sp, color = Color.Gray)
                    }
                }
                TextButton(enabled = !store.linuxInstalling, onClick = {
                    store.linuxInstalling = true
                    store.linuxInstallStatus = "正在准备安装…"
                    AppScope.scope.launch {
                        try {
                            withContext(Dispatchers.IO) {
                                store.linuxInstall { msg -> store.linuxInstallStatus = msg }
                            }
                            store.updateLinuxInstalledVersion(LocalLinux.ALPINE_VERSION)
                            status = "本地 Linux 安装完成"
                            Toast.makeText(ctx, "本地 Linux 安装完成", Toast.LENGTH_SHORT).show()
                        } catch (e: Exception) {
                            val msg = e.message ?: "安装失败，检查网络后再试。"
                            status = msg
                            Toast.makeText(ctx, msg, Toast.LENGTH_LONG).show()
                        }
                        store.linuxInstalling = false
                    }
                }) {
                    Text(
                        if (store.linuxInstalledVersion != null) "重新安装Linux环境" else "安装Linux环境",
                        color = Color(0xFF007AFF)
                    )
                }
                TextButton(onClick = {
                    if (store.linuxInstalledVersion == null) {
                        status = "先安装 Linux 环境"
                        Toast.makeText(ctx, "先安装 Linux 环境", Toast.LENGTH_SHORT).show()
                    } else {
                        showLinuxTerminal = true
                    }
                }) { Text("打开Linux终端", color = Color(0xFF007AFF)) }
                if (store.linuxInstalledVersion != null) {
                    TextButton(enabled = !store.linuxInstalling,
                        onClick = { confirmDeleteLinux = true }) {
                        Text("删除Linux环境", color = Color.Red)
                    }
                }
            }

            if (settingsPage == "数据") SectionCard("数据", footer = "导出文本里含 sk，不要发给别人。和苹果版之间也能互相导入。") {
                Row {
                    TextButton(onClick = {
                        val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        cm.setPrimaryClip(ClipData.newPlainText("极简AI配置", store.exportConfig()))
                        status = "配置已复制到剪贴板，里面含 sk，不要外传。"
                        Toast.makeText(ctx, "配置已复制，含 sk 不要外传", Toast.LENGTH_LONG).show()
                    }) { Text("导出配置", color = Color(0xFF007AFF)) }
                    TextButton(onClick = {
                        importText = ""
                        importError = null
                        showImport = true
                    }) { Text("导入配置", color = Color(0xFF007AFF)) }
                }
                Text(
                    "清空所有对话", color = Color.Red, fontSize = 16.sp,
                    modifier = Modifier.fillMaxWidth()
                        .clickable { confirmClear = true }
                        .padding(vertical = 8.dp)
                )
            }

            if (settingsPage == "关于") SectionCard("关于") {
                TextButton(onClick = { showHelp = true }) { Text("▤  说明", color = Color(0xFF007AFF)) }
                TextButton(onClick = {
                    try {
                        ctx.startActivity(
                            Intent(
                                Intent.ACTION_VIEW,
                                Uri.parse("https://github.com/jiajiaxiang2691/jijian-ai/issues/new")
                            )
                        )
                    } catch (e: Exception) {
                        Toast.makeText(ctx, "打不开浏览器", Toast.LENGTH_SHORT).show()
                    }
                }) { Text("🐞  反馈", color = Color(0xFF007AFF)) }
                TextButton(onClick = {
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(
                            Intent.EXTRA_TEXT,
                            "极简AI 下载：https://github.com/jiajiaxiang2691/jijian-ai/releases/latest"
                        )
                    }
                    ctx.startActivity(Intent.createChooser(intent, "分享"))
                }) { Text("⇪  分享", color = Color(0xFF007AFF)) }
                Row(Modifier.fillMaxWidth()) {
                    Text("版本", modifier = Modifier.weight(1f))
                    Text("1.8.16", color = Color.Gray)
                }
            }
            Spacer(Modifier.height(24.dp))
        }
    }

    if (addingSSH) {
        SSHEditDialog(store, null, onDismiss = { addingSSH = false }) { status = null }
    }
    editingSSH?.let { sv ->
        SSHEditDialog(store, sv, onDismiss = { editingSSH = null }) { status = null }
    }
    deletingSSH?.let { sv ->
        AlertDialog(
            onDismissRequest = { deletingSSH = null },
            title = { Text("删除服务器") },
            text = { Text("确定删除「${sv.name}」吗？保存的密码也会一起删掉。") },
            confirmButton = {
                TextButton(onClick = {
                    store.deleteSSHServer(sv)
                    deletingSSH = null
                }) { Text("删除", color = Color.Red) }
            },
            dismissButton = {
                TextButton(onClick = { deletingSSH = null }) { Text("取消") }
            }
        )
    }
    if (showSSHTerminal) {
        store.activeSSH?.let { sv ->
            SSHTerminalDialog(store, sv) { showSSHTerminal = false }
        }
    }
    if (showLinuxTerminal) {
        LinuxTerminalDialog(store) { showLinuxTerminal = false }
    }
    if (confirmDeleteLinux) {
        AlertDialog(
            onDismissRequest = { confirmDeleteLinux = false },
            title = { Text("删除Linux环境") },
            text = { Text("确定删除本地 Linux 环境吗？装过的软件会一起没掉，/workspace 工作区里的文件会保留，重新安装后还在。") },
            confirmButton = {
                TextButton(onClick = {
                    confirmDeleteLinux = false
                    AppScope.scope.launch {
                        withContext(Dispatchers.IO) { store.linuxDelete() }
                        store.updateLinuxInstalledVersion(null)
                        status = "本地 Linux 环境已删除，/workspace 文件保留"
                    }
                }) { Text("删除", color = Color.Red) }
            },
            dismissButton = {
                TextButton(onClick = { confirmDeleteLinux = false }) { Text("取消") }
            }
        )
    }
    if (showHelp) {
        Dialog(onDismissRequest = { showHelp = false },
            properties = DialogProperties(usePlatformDefaultWidth = false)) {
            AppBackdrop {
                Column(Modifier.fillMaxSize()) {
                    Row(
                        Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("‹", fontSize = 30.sp, color = Color(0xFF007AFF),
                            modifier = Modifier.clickable { showHelp = false }
                                .padding(horizontal = 6.dp))
                        Text(
                            "说明", fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.weight(1f),
                            textAlign = androidx.compose.ui.text.style.TextAlign.Center
                        )
                        Spacer(Modifier.width(30.dp))
                    }
                    Column(
                        Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                            .padding(horizontal = 14.dp, vertical = 8.dp),
                        verticalArrangement = Arrangement.spacedBy(18.dp)
                    ) {
                        for ((title, body) in HELP_SECTIONS) {
                            SectionCard(title) { Text(body, fontSize = 15.sp) }
                        }
                        Spacer(Modifier.height(24.dp))
                    }
                }
            }
        }
    }
    if (showImport) {
        AlertDialog(
            onDismissRequest = { showImport = false },
            title = { Text("导入配置") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("把导出配置那段文本粘贴进来，同名服务商会覆盖更新。", fontSize = 14.sp, color = Color.Gray)
                    OutlinedTextField(
                        value = importText, onValueChange = { importText = it },
                        label = { Text("配置文本") },
                        modifier = Modifier.fillMaxWidth().heightIn(min = 140.dp)
                    )
                    importError?.let { Text(it, color = Color.Red, fontSize = 13.sp) }
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    try {
                        val result = store.importConfig(importText)
                        models = store.active.models
                        status = result
                        showImport = false
                        Toast.makeText(ctx, result, Toast.LENGTH_LONG).show()
                    } catch (e: IllegalArgumentException) {
                        importError = e.message ?: "导入失败，检查一下文本。"
                    } catch (e: Exception) {
                        importError = "导入失败：" + friendlyError(e)
                    }
                }) { Text("导入") }
            },
            dismissButton = {
                TextButton(onClick = { showImport = false }) { Text("取消") }
            }
        )
    }
    if (showAddPreset) {
        AddPresetDialog(store) { showAddPreset = false }
    }
    if (addingProvider) {
        ProviderEditDialog(store, null, onDismiss = { addingProvider = false }) {
            models = emptyList()
            status = null
        }
    }
    editingProvider?.let { p ->
        ProviderEditDialog(store, p, onDismiss = { editingProvider = null }) {
            models = store.active.models
            status = null
        }
    }
    deletingProvider?.let { p ->
        AlertDialog(
            onDismissRequest = { deletingProvider = null },
            title = { Text("删除服务商") },
            text = { Text("确定删除「${p.name}」吗？它的 sk 也会一起删掉。") },
            confirmButton = {
                TextButton(onClick = {
                    store.deleteProvider(p)
                    models = store.active.models
                    deletingProvider = null
                }) { Text("删除", color = Color.Red) }
            },
            dismissButton = {
                TextButton(onClick = { deletingProvider = null }) { Text("取消") }
            }
        )
    }
    if (confirmClear) {
        AlertDialog(
            onDismissRequest = { confirmClear = false },
            title = { Text("确定清空所有对话？") },
            confirmButton = {
                TextButton(onClick = {
                    store.deleteAllConversations()
                    confirmClear = false
                }) { Text("清空", color = Color.Red) }
            },
            dismissButton = {
                TextButton(onClick = { confirmClear = false }) { Text("取消") }
            }
        )
    }
    if (pickChatModel) {
        ModelPickerDialog(
            models = models,
            selected = store.active.model,
            onPick = { m -> store.updateActive { it.copy(model = m) } },
            onDismiss = { pickChatModel = false }
        )
    }
    if (pickVideoModel) {
        ModelPickerDialog(
            models = models,
            selected = store.videoProvider.videoModel ?: "",
            onPick = { m -> store.setVideoModel(m, store.videoProvider) },
            onDismiss = { pickVideoModel = false }
        )
    }
    if (pickImageProvider) {
        AlertDialog(
            onDismissRequest = { pickImageProvider = false },
            title = { Text("图片服务商") },
            text = {
                Column(Modifier.verticalScroll(rememberScrollState())) {
                    TextButton(onClick = {
                        store.setImageProvider(null)
                        pickImageProvider = false
                    }) {
                        Text((if (store.imageProviderID == null) "✓ " else "○ ") + "跟当前聊天同一套")
                    }
                    for (p in store.providers) {
                        TextButton(onClick = {
                            store.setImageProvider(p.id)
                            pickImageProvider = false
                        }) {
                            Text((if (store.imageProviderID == p.id) "✓ " else "○ ") + p.name)
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { pickImageProvider = false }) { Text("取消") }
            }
        )
    }
    if (pickVideoProvider) {
        AlertDialog(
            onDismissRequest = { pickVideoProvider = false },
            title = { Text("视频服务商") },
            text = {
                Column(Modifier.verticalScroll(rememberScrollState())) {
                    TextButton(onClick = {
                        store.setVideoProvider(null)
                        models = store.videoProvider.models
                        pickVideoProvider = false
                    }) {
                        Text((if (store.videoProviderID == null) "✓ " else "○ ") + "跟当前聊天同一套")
                    }
                    for (p in store.providers) {
                        TextButton(onClick = {
                            store.setVideoProvider(p.id)
                            models = store.videoProvider.models
                            pickVideoProvider = false
                        }) {
                            Text((if (store.videoProviderID == p.id) "✓ " else "○ ") + p.name)
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { pickVideoProvider = false }) { Text("取消") }
            }
        )
    }
    if (pickEffort) {
        AlertDialog(
            onDismissRequest = { pickEffort = false },
            title = { Text("思考强度") },
            text = {
                Column {
                    for ((value, label) in effortLabels) {
                        TextButton(onClick = {
                            store.updateReasoningEffort(value)
                            pickEffort = false
                        }) {
                            Text((if (store.reasoningEffort == value) "✓ " else "○ ") + label)
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { pickEffort = false }) { Text("取消") }
            }
        )
    }
}
