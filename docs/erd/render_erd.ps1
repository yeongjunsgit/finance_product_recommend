param([string]$Directory = $PSScriptRoot)
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
Get-ChildItem -LiteralPath $Directory -Filter '*.draw.json' | ForEach-Object {
    $drawing = Get-Content -Raw -Encoding UTF8 -LiteralPath $_.FullName | ConvertFrom-Json
    $bitmap = [System.Drawing.Bitmap]::new([int]$drawing.width,[int]$drawing.height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([System.Drawing.ColorTranslator]::FromHtml('#151A23'))
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    foreach ($op in $drawing.ops) {
        switch ($op.kind) {
            'rect' {
                $brush = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml($op.fill))
                $pen = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml($op.stroke),1)
                $graphics.FillRectangle($brush,[single]$op.x,[single]$op.y,[single]$op.w,[single]$op.h)
                $graphics.DrawRectangle($pen,[single]$op.x,[single]$op.y,[single]$op.w,[single]$op.h)
                $brush.Dispose();$pen.Dispose()
            }
            'line' {
                $pen = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml($op.color),2)
                $graphics.DrawLine($pen,[single]$op.x1,[single]$op.y1,[single]$op.x2,[single]$op.y2)
                $pen.Dispose()
            }
            'text' {
                $style = [System.Drawing.FontStyle]::Regular
                if ($op.bold) {$style = [System.Drawing.FontStyle]::Bold}
                $font = [System.Drawing.Font]::new('Malgun Gothic',[single]$op.size,$style,[System.Drawing.GraphicsUnit]::Pixel)
                $brush = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml($op.color))
                $row = 0
                foreach ($line in ($op.text -split "`n")) {
                    $graphics.DrawString($line,$font,$brush,[single]$op.x,[single]($op.y + $row * ($op.size + 5)))
                    $row++
                }
                $font.Dispose();$brush.Dispose()
            }
        }
    }
    $target = Join-Path $Directory ($_.Name.Replace('.draw.json','.png'))
    $bitmap.Save($target,[System.Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose();$bitmap.Dispose()
    Write-Output $target
}
