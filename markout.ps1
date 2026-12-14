# MarkOut: convert Markdown on the clipboard to rich text (HTML) for Outlook, Teams and other apps.
# Source: https://github.com/jonwadsworth/MarkOut
# Version: 1.0.0
#
# What it does: reads text from the clipboard, converts Markdown to HTML, and puts both the HTML
# and the original text back on the clipboard. It reads nothing else and sends nothing anywhere.
#
# Safety: raw HTML inside the Markdown is shown as text, not passed through, and links or images
# that use anything other than http, https, mailto or tel are replaced with "#".
#Requires -Version 7.2

Add-Type -AssemblyName System.Windows.Forms

$md = [System.Windows.Forms.Clipboard]::GetText()
if (-not $md) { exit }

function ConvertTo-SafeHtml {
    param([Parameter(Mandatory)][string]$Markdown)

    # ConvertFrom-Markdown loads the Markdig library that ships with PowerShell 7.
    $null = ConvertFrom-Markdown -InputObject ' '

    $builder = [Markdig.MarkdownPipelineBuilder]::new()
    $builder = [Markdig.MarkdownExtensions]::UseAdvancedExtensions($builder)
    $builder = [Markdig.MarkdownExtensions]::DisableHtml($builder)
    $pipeline = $builder.Build()

    $doc = [Markdig.Markdown]::Parse($Markdown, $pipeline)

    $linkSchemes  = @('http', 'https', 'mailto', 'tel')
    $imageSchemes = @('http', 'https')

    foreach ($node in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($doc)) {
        $isLink = $node -is [Markdig.Syntax.Inlines.LinkInline]
        $isAuto = $node -is [Markdig.Syntax.Inlines.AutolinkInline]
        if (-not ($isLink -or $isAuto)) { continue }

        $allowed = if ($isLink -and $node.IsImage) { $imageSchemes } else { $linkSchemes }
        $url = [string]$node.Url
        # Browsers ignore whitespace and control characters inside a scheme ("java\tscript:"), so drop them before checking.
        $compact = ($url -replace '[\x00-\x20\x7F]', '').ToLowerInvariant()
        if ($compact -match '^([a-z][a-z0-9+.\-]*):') {
            if ($allowed -notcontains $Matches[1]) { $node.Url = '#' }
        }
    }

    return [Markdig.Markdown]::ToHtml($doc, $pipeline)
}

$html = ConvertTo-SafeHtml -Markdown $md

$prefix = "<html><body>`r`n<!--StartFragment-->"
$suffix = "<!--EndFragment-->`r`n</body></html>"

$enc    = [System.Text.Encoding]::UTF8
$hdrTpl = "Version:0.9`r`nStartHTML:AAAAAAAAAA`r`nEndHTML:BBBBBBBBBB`r`nStartFragment:CCCCCCCCCC`r`nEndFragment:DDDDDDDDDD`r`n"
$hdrLen = $enc.GetByteCount($hdrTpl)
$preLen = $enc.GetByteCount($prefix)
$htmLen = $enc.GetByteCount($html)
$sufLen = $enc.GetByteCount($suffix)

$sH = $hdrLen
$sF = $hdrLen + $preLen
$eF = $sF + $htmLen
$eH = $eF + $sufLen

$header = $hdrTpl
$header = $header.Replace('AAAAAAAAAA', ('{0:D10}' -f $sH))
$header = $header.Replace('BBBBBBBBBB', ('{0:D10}' -f $eH))
$header = $header.Replace('CCCCCCCCCC', ('{0:D10}' -f $sF))
$header = $header.Replace('DDDDDDDDDD', ('{0:D10}' -f $eF))

$cfHtml = $header + $prefix + $html + $suffix

$dataObj = New-Object System.Windows.Forms.DataObject
$dataObj.SetData('HTML Format', $cfHtml)
$dataObj.SetData([System.Windows.Forms.DataFormats]::UnicodeText, $md)
[System.Windows.Forms.Clipboard]::SetDataObject($dataObj, $true)
