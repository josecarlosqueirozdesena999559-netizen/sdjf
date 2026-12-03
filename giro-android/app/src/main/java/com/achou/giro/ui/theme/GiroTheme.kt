package com.achou.giro.ui.theme

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.OffsetMapping
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.TransformedText
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.achou.giro.R

object GiroColors {
    val Background = Color(0xFF080A08)
    val TabBar = Color(0xFF0B0E0B)
    val Sheet = Color(0xF50E110E)
    val Surface = Color(0xFF141714)
    val SurfaceElevated = Color(0xFF1C201C)
    val Accent = Color(0xFFA8F22A)
    val AccentSoft = Color(0xFFA8F22A).copy(alpha = 0.14f)
    val TextPrimary = Color.White
    val TextSecondary = Color(0xFF92968F)
    val Hairline = Color.White.copy(alpha = 0.10f)
    val BorderStrong = Color.White.copy(alpha = 0.18f)
    val Danger = Color(0xFFFF5C5C)
    val StarYellow = Color(0xFFFFC53D)
}

val GiroInterFamily = FontFamily(
    Font(R.font.inter_regular, FontWeight.Normal),
    Font(R.font.inter_medium, FontWeight.Medium),
    Font(R.font.inter_semibold, FontWeight.SemiBold),
    Font(R.font.inter_bold, FontWeight.Bold),
    Font(R.font.inter_extrabold, FontWeight.ExtraBold)
)

fun giroTextStyle(
    sizeSp: Float,
    weight: FontWeight = FontWeight.Normal,
    color: Color = GiroColors.TextPrimary,
    letterSpacing: TextUnit = TextUnit.Unspecified
): TextStyle = TextStyle(
    fontFamily = GiroInterFamily,
    fontWeight = weight,
    fontSize = sizeSp.sp,
    color = color,
    letterSpacing = letterSpacing
)

@Composable
fun GiroTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = GiroColors.Accent,
            onPrimary = GiroColors.Background,
            background = GiroColors.Background,
            onBackground = GiroColors.TextPrimary,
            surface = GiroColors.Surface,
            onSurface = GiroColors.TextPrimary,
            error = GiroColors.Danger
        ),
        content = content
    )
}

@Composable
fun GiroBackButton(onClick: () -> Unit, modifier: Modifier = Modifier) {
    val focusManager = LocalFocusManager.current
    Box(
        modifier = modifier
            .size(42.dp)
            .clip(CircleShape)
            .background(GiroColors.Surface)
            .border(1.dp, GiroColors.Hairline, CircleShape)
            .clickable {
                focusManager.clearFocus()
                onClick()
            },
        contentAlignment = Alignment.Center
    ) {
        Icon(
            imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowLeft,
            contentDescription = "Voltar",
            tint = GiroColors.TextPrimary,
            modifier = Modifier.size(22.dp)
        )
    }
}

@Composable
fun GiroPrimaryButton(
    title: String,
    modifier: Modifier = Modifier,
    trailingIcon: ImageVector? = Icons.AutoMirrored.Rounded.ArrowForward,
    enabled: Boolean = true,
    onClick: () -> Unit
) {
    val focusManager = LocalFocusManager.current
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.97f else 1f, label = "primaryBtnScale")

    Button(
        onClick = {
            onClick()
            focusManager.clearFocus()
        },
        enabled = enabled,
        interactionSource = interaction,
        shape = RoundedCornerShape(16.dp),
        contentPadding = PaddingValues(horizontal = 20.dp, vertical = 0.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = GiroColors.Accent,
            contentColor = GiroColors.Background,
            disabledContainerColor = GiroColors.Accent.copy(alpha = 0.45f),
            disabledContentColor = GiroColors.Background.copy(alpha = 0.7f)
        ),
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minWidth = 1.dp, minHeight = 54.dp)
            .height(54.dp)
            .scale(scale)
    ) {
        Text(
            text = title,
            style = giroTextStyle(16f, FontWeight.Bold, GiroColors.Background),
            maxLines = 1
        )
        if (trailingIcon != null) {
            Spacer(modifier = Modifier.width(8.dp))
            Icon(
                imageVector = trailingIcon,
                contentDescription = null,
                tint = GiroColors.Background,
                modifier = Modifier.size(18.dp)
            )
        }
    }
}

@Composable
fun GiroSecondaryButton(
    title: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    onClick: () -> Unit
) {
    val focusManager = LocalFocusManager.current
    OutlinedButton(
        onClick = {
            onClick()
            focusManager.clearFocus()
        },
        enabled = enabled,
        shape = RoundedCornerShape(16.dp),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 0.dp),
        border = BorderStroke(1.dp, GiroColors.BorderStrong),
        colors = ButtonDefaults.outlinedButtonColors(
            containerColor = GiroColors.Surface,
            contentColor = GiroColors.TextPrimary
        ),
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minWidth = 1.dp, minHeight = 54.dp)
            .height(54.dp)
    ) {
        Text(
            text = title,
            style = giroTextStyle(15.5f, FontWeight.Bold, GiroColors.TextPrimary),
            maxLines = 1
        )
    }
}

class CpfCnpjVisualTransformation : VisualTransformation {
    override fun filter(text: AnnotatedString): TransformedText {
        val digits = text.text.filter { it.isDigit() }.take(14)
        val formatted = formatCpfCnpjDigits(digits)

        val offsetMapping = object : OffsetMapping {
            override fun originalToTransformed(offset: Int): Int {
                val safe = offset.coerceIn(0, digits.length)
                if (digits.length <= 11) {
                    var extra = 0
                    if (safe > 3) extra++
                    if (safe > 6) extra++
                    if (safe > 9) extra++
                    return (safe + extra).coerceAtMost(formatted.length)
                } else {
                    var extra = 0
                    if (safe > 2) extra++
                    if (safe > 5) extra++
                    if (safe > 8) extra++
                    if (safe > 12) extra++
                    return (safe + extra).coerceAtMost(formatted.length)
                }
            }

            override fun transformedToOriginal(offset: Int): Int {
                val prefix = formatted.take(offset.coerceIn(0, formatted.length))
                return prefix.count { it.isDigit() }.coerceAtMost(digits.length)
            }
        }
        return TransformedText(AnnotatedString(formatted), offsetMapping)
    }
}

fun formatCpfCnpjDigits(raw: String): String {
    val lim = raw.filter { it.isDigit() }.take(14)
    val sb = StringBuilder()
    if (lim.length <= 11) {
        lim.forEachIndexed { idx, ch ->
            if (idx == 3 || idx == 6) sb.append('.')
            if (idx == 9) sb.append('-')
            sb.append(ch)
        }
    } else {
        lim.forEachIndexed { idx, ch ->
            if (idx == 2 || idx == 5) sb.append('.')
            if (idx == 8) sb.append('/')
            if (idx == 12) sb.append('-')
            sb.append(ch)
        }
    }
    return sb.toString()
}

@Composable
fun GiroSingleTextField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    keyboardType: KeyboardType = KeyboardType.Text,
    capitalization: KeyboardCapitalization = KeyboardCapitalization.None,
    isPassword: Boolean = false,
    visualTransformation: VisualTransformation = VisualTransformation.None,
    imeAction: ImeAction = ImeAction.Next,
    onSubmit: () -> Unit = {}
) {
    var focused by remember { mutableStateOf(false) }
    var revealed by remember { mutableStateOf(false) }

    Column(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier.weight(1f),
                contentAlignment = Alignment.CenterStart
            ) {
                if (value.isEmpty()) {
                    Text(
                        text = placeholder,
                        style = giroTextStyle(18f, FontWeight.Medium, GiroColors.TextSecondary.copy(alpha = 0.65f))
                    )
                }
                BasicTextField(
                    value = value,
                    onValueChange = onValueChange,
                    singleLine = true,
                    textStyle = giroTextStyle(18f, FontWeight.Medium, GiroColors.TextPrimary),
                    cursorBrush = SolidColor(GiroColors.Accent),
                    visualTransformation = if (isPassword && !revealed) {
                        PasswordVisualTransformation()
                    } else {
                        visualTransformation
                    },
                    keyboardOptions = KeyboardOptions(
                        keyboardType = keyboardType,
                        capitalization = capitalization,
                        imeAction = imeAction
                    ),
                    keyboardActions = KeyboardActions(
                        onDone = { onSubmit() },
                        onNext = { onSubmit() },
                        onGo = { onSubmit() }
                    ),
                    modifier = Modifier
                        .fillMaxWidth()
                        .onFocusChanged { focused = it.isFocused }
                )
            }

            if (isPassword) {
                Icon(
                    imageVector = if (revealed) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                    contentDescription = if (revealed) "Ocultar senha" else "Mostrar senha",
                    tint = GiroColors.TextSecondary,
                    modifier = Modifier
                        .size(22.dp)
                        .clickable { revealed = !revealed }
                )
            }
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(if (focused) 2.dp else 1.dp)
                .background(if (focused) GiroColors.Accent else GiroColors.BorderStrong)
        )
    }
}

@Composable
fun GiroStepProgressBar(progress: Float, modifier: Modifier = Modifier) {
    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(4.dp)
            .clip(CircleShape)
            .background(GiroColors.Hairline)
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth(progress.coerceIn(0f, 1f))
                .height(4.dp)
                .clip(CircleShape)
                .background(GiroColors.Accent)
        )
    }
}

fun formatCurrencyBr(value: Double): String =
    "R$ " + String.format(java.util.Locale("pt", "BR"), "%.2f", value)
