$script:CurrentUiLang = 'ko'

function Get-SupportedLanguages {
    return @(
        @{ Code = 'ko';    Name = '한국어' }
        @{ Code = 'en';    Name = 'English' }
        @{ Code = 'ja';    Name = '日本語' }
        @{ Code = 'zh-CN'; Name = '简体中文' }
        @{ Code = 'zh-TW'; Name = '繁體中文' }
        @{ Code = 'es';    Name = 'Español' }
        @{ Code = 'fr';    Name = 'Français' }
        @{ Code = 'de';    Name = 'Deutsch' }
        @{ Code = 'ru';    Name = 'Русский' }
        @{ Code = 'ar';    Name = 'العربية' }
        @{ Code = 'hi';    Name = 'हिन्दी' }
        @{ Code = 'pt';    Name = 'Português' }
        @{ Code = 'id';    Name = 'Bahasa Indonesia' }
        @{ Code = 'vi';    Name = 'Tiếng Việt' }
        @{ Code = 'it';    Name = 'Italiano' }
        @{ Code = 'th';    Name = 'ไทย' }
        @{ Code = 'tr';    Name = 'Türkçe' }
        @{ Code = 'nl';    Name = 'Nederlands' }
        @{ Code = 'pl';    Name = 'Polski' }
        @{ Code = 'uk';    Name = 'Українська' }
        @{ Code = 'sv';    Name = 'Svenska' }
    )
}

function Test-SupportedLanguage([string]$Code) {
    foreach ($item in (Get-SupportedLanguages)) {
        if ($item.Code -eq $Code) { return $true }
    }
    return $false
}

function Set-UiLanguage([string]$Code) {
    if (Test-SupportedLanguage $Code) {
        $script:CurrentUiLang = $Code
    } else {
        $script:CurrentUiLang = 'ko'
    }
}

function Get-UiLanguage {
    return $script:CurrentUiLang
}

function Get-UiLanguageName([string]$Code = $script:CurrentUiLang) {
    foreach ($item in (Get-SupportedLanguages)) {
        if ($item.Code -eq $Code) { return $item.Name }
    }
    return '한국어'
}

function T([string]$Key, [object[]]$FmtArgs = @()) {
    $pack = $script:UiLangPacks[$script:CurrentUiLang]
    $text = $null
    if ($pack -and $pack.ContainsKey($Key)) {
        $text = $pack[$Key]
    } elseif ($script:UiLangPacks['en'].ContainsKey($Key)) {
        $text = $script:UiLangPacks['en'][$Key]
    } elseif ($script:UiLangPacks['ko'].ContainsKey($Key)) {
        $text = $script:UiLangPacks['ko'][$Key]
    } else {
        $text = $Key
    }
    if ($null -ne $FmtArgs -and $FmtArgs.Count -gt 0) {
        try { return [string]::Format($text, $FmtArgs) } catch { return $text }
    }
    return $text
}

function Get-ThemeDisplayName([string]$ThemeKey) {
    switch ($ThemeKey) {
        '다크'      { return (T 'theme_dark') }
        '노드 오로라' { return (T 'theme_nord') }
        '웜 차콜'    { return (T 'theme_charcoal') }
        '세피아'     { return (T 'theme_sepia') }
        '라이트'     { return (T 'theme_light') }
        default     { return $ThemeKey }
    }
}