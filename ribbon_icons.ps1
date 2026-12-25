function New-RibbonVectorIcon([string]$Kind, [System.Drawing.Color]$Color, [int]$Size = 22) {
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.Clear([System.Drawing.Color]::Transparent)
    $pen = New-Object System.Drawing.Pen($Color, 1.8)
    $pen.StartCap = 'Round'
    $pen.EndCap = 'Round'
    $pen.LineJoin = 'Round'
    $brush = New-Object System.Drawing.SolidBrush($Color)

    try {
        switch ($Kind) {
            'summary' {
                $g.DrawRectangle($pen, 3, 3, 7, 7)
                $g.DrawRectangle($pen, 12, 3, 7, 7)
                $g.DrawRectangle($pen, 3, 12, 7, 7)
                $g.DrawRectangle($pen, 12, 12, 7, 7)
            }
            'theme' {
                $g.DrawEllipse($pen, 6, 6, 10, 10)
                $g.DrawLine($pen, 11, 2, 11, 4)
                $g.DrawLine($pen, 11, 18, 11, 20)
                $g.DrawLine($pen, 2, 11, 4, 11)
                $g.DrawLine($pen, 18, 11, 20, 11)
                $g.DrawLine($pen, 5, 5, 6, 6)
                $g.DrawLine($pen, 16, 16, 17, 17)
                $g.DrawLine($pen, 17, 5, 16, 6)
                $g.DrawLine($pen, 6, 16, 5, 17)
            }
            'language' {
                $g.DrawEllipse($pen, 3, 3, 16, 16)
                $g.DrawLine($pen, 3, 11, 19, 11)
                $g.DrawArc($pen, 6, 3, 10, 16, 90, 180)
            }
            'help' {
                $g.DrawEllipse($pen, 4, 3, 14, 14)
                $g.DrawArc($pen, 8, 6, 6, 6, 180, 200)
                $g.DrawLine($pen, 11, 12, 11, 14)
                $g.FillEllipse($brush, 10, 16, 2, 2)
            }
            'sources' {
                $pts = [System.Drawing.Point[]]@(
                    (New-Object System.Drawing.Point(2, 6)),
                    (New-Object System.Drawing.Point(2, 18)),
                    (New-Object System.Drawing.Point(20, 18)),
                    (New-Object System.Drawing.Point(20, 8)),
                    (New-Object System.Drawing.Point(10, 8)),
                    (New-Object System.Drawing.Point(8, 6))
                )
                $g.DrawPolygon($pen, $pts)
            }
            'excludes' {
                $g.DrawEllipse($pen, 3, 3, 16, 16)
                $g.DrawLine($pen, 6, 16, 16, 6)
            }
            'drive' {
                $g.DrawRectangle($pen, 3, 5, 16, 12)
                $g.DrawLine($pen, 3, 13, 19, 13)
                $g.FillEllipse($brush, 15, 14, 2, 2)
            }
            'full' {
                $g.DrawRectangle($pen, 3, 3, 13, 13)
                $g.DrawRectangle($pen, 7, 7, 13, 13)
                $g.DrawLine($pen, 10, 13, 13, 16)
                $g.DrawLine($pen, 13, 16, 18, 10)
            }
            'schedule' {
                $g.DrawEllipse($pen, 3, 3, 16, 16)
                $g.DrawLine($pen, 11, 6, 11, 11)
                $g.DrawLine($pen, 11, 11, 15, 13)
            }
            'start' {
                $pts = [System.Drawing.Point[]]@(
                    (New-Object System.Drawing.Point(6, 4)),
                    (New-Object System.Drawing.Point(18, 11)),
                    (New-Object System.Drawing.Point(6, 18))
                )
                $g.FillPolygon($brush, $pts)
            }
            'stop' {
                $g.FillRectangle($brush, 5, 5, 12, 12)
            }
            'restore' {
                $g.DrawArc($pen, 4, 4, 14, 14, 40, 260)
                $pts = [System.Drawing.Point[]]@(
                    (New-Object System.Drawing.Point(4, 3)),
                    (New-Object System.Drawing.Point(4, 8)),
                    (New-Object System.Drawing.Point(9, 8))
                )
                $g.DrawLines($pen, $pts)
            }
            'install' {
                $g.DrawRectangle($pen, 3, 13, 16, 6)
                $g.DrawLine($pen, 11, 3, 11, 11)
                $g.DrawLine($pen, 7, 8, 11, 12)
                $g.DrawLine($pen, 15, 8, 11, 12)
            }
            'logs' {
                $g.DrawRectangle($pen, 4, 3, 14, 16)
                $g.DrawLine($pen, 7, 8, 15, 8)
                $g.DrawLine($pen, 7, 12, 15, 12)
                $g.DrawLine($pen, 7, 16, 12, 16)
            }
            'add' {
                $g.DrawEllipse($pen, 3, 3, 16, 16)
                $g.DrawLine($pen, 11, 7, 11, 15)
                $g.DrawLine($pen, 7, 11, 15, 11)
            }
            'delete' {
                $g.DrawRectangle($pen, 5, 6, 12, 13)
                $g.DrawLine($pen, 3, 6, 19, 6)
                $g.DrawLine($pen, 8, 3, 14, 3)
                $g.DrawLine($pen, 9, 10, 9, 15)
                $g.DrawLine($pen, 13, 10, 13, 15)
            }
            'save' {
                $g.DrawRectangle($pen, 3, 3, 16, 16)
                $g.DrawRectangle($pen, 6, 3, 9, 5)
                $g.DrawRectangle($pen, 6, 12, 10, 7)
            }
            'load' {
                $g.DrawRectangle($pen, 3, 12, 16, 7)
                $g.DrawLine($pen, 11, 11, 11, 3)
                $g.DrawLine($pen, 7, 7, 11, 3)
                $g.DrawLine($pen, 15, 7, 11, 3)
            }
            'export' {
                $g.DrawRectangle($pen, 3, 5, 13, 14)
                $g.DrawLine($pen, 11, 11, 19, 3)
                $g.DrawLine($pen, 14, 3, 19, 3)
                $g.DrawLine($pen, 19, 3, 19, 8)
            }
            'reset' {
                $g.DrawArc($pen, 4, 4, 14, 14, 60, 260)
                $g.DrawLine($pen, 15, 3, 17, 7)
                $g.DrawLine($pen, 17, 7, 13, 8)
            }
            'refresh' {
                $g.DrawArc($pen, 4, 4, 14, 14, 20, 290)
                $g.DrawLine($pen, 16, 4, 18, 9)
                $g.DrawLine($pen, 18, 9, 13, 9)
            }
            'folder_open' {
                $g.DrawRectangle($pen, 2, 7, 18, 11)
                $g.DrawLine($pen, 2, 7, 7, 4)
                $g.DrawLine($pen, 7, 4, 12, 4)
                $g.DrawLine($pen, 12, 4, 14, 7)
            }
            'check' {
                $g.DrawLine($pen, 4, 11, 9, 16)
                $g.DrawLine($pen, 9, 16, 18, 6)
            }
            default {
                $g.DrawRectangle($pen, 4, 4, 14, 14)
            }
        }
    } finally {
        $pen.Dispose()
        $brush.Dispose()
        $g.Dispose()
    }
    return $bmp
}
