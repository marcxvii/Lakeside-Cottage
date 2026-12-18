param(
    [Parameter(Mandatory = $true)][string]$Before,
    [Parameter(Mandatory = $true)][string]$After,
    [string]$Output = '',
    [int]$CellWidth = 512
)
$ErrorActionPreference = 'Stop'

$beforeDir = (Resolve-Path -LiteralPath $Before).Path
$afterDir = (Resolve-Path -LiteralPath $After).Path
if ($Output) {
    $outPath = [System.IO.Path]::GetFullPath($Output)
    $outDir = Split-Path -Parent $outPath
    if ($outDir -and !(Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
} else {
    $outPath = Join-Path $env:TEMP ("Lakeside-compare-" + [guid]::NewGuid().ToString('N') + ".png")
}
$reportPath = [System.IO.Path]::ChangeExtension($outPath, '.txt')

Add-Type -AssemblyName System.Drawing
$code = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

public static class CaptureCompare {
    public static string Run(string outPath, string reportPath, string beforeDir, string afterDir, int cellW) {
        var files = Directory.GetFiles(beforeDir, "*.png");
        Array.Sort(files, (x, y) => string.Compare(Path.GetFileName(x), Path.GetFileName(y), StringComparison.OrdinalIgnoreCase));
        var names = new List<string>();
        var beforePaths = new List<string>();
        var afterPaths = new List<string>();
        var skipped = new List<string>();
        foreach (var f in files) {
            string name = Path.GetFileNameWithoutExtension(f);
            string a = Path.Combine(afterDir, name + ".png");
            if (!File.Exists(a)) { skipped.Add(name); continue; }
            names.Add(name); beforePaths.Add(f); afterPaths.Add(a);
        }
        if (names.Count == 0) throw new Exception("No matching screenshot names between Before and After");

        int n = names.Count;
        var beforeStats = new double[n][];
        var afterStats = new double[n][];
        var rmse = new double[n];
        for (int i = 0; i < n; i++) {
            beforeStats[i] = Stats(beforePaths[i]);
            afterStats[i] = Stats(afterPaths[i]);
            rmse[i] = Rmse(beforePaths[i], afterPaths[i]);
        }

        int cellH = (int)Math.Round(cellW * 9.0 / 16.0);
        SaveSheet(outPath, names.ToArray(), beforePaths.ToArray(), afterPaths.ToArray(), beforeStats, afterStats, rmse, cellW, cellH);

        var sb = new StringBuilder();
        sb.AppendLine(String.Format("{0,-26} {1,10} {2,10} {3,10} {4,10} {5,8}", "shot", "beforeLum", "afterLum", "dLum", "sdBefore", "RMSE"));
        for (int i = 0; i < n; i++) {
            sb.AppendLine(String.Format("{0,-26} {1,10:F2} {2,10:F2} {3,10:F2} {4,10:F2} {5,8}",
                names[i],
                beforeStats[i][5],
                afterStats[i][5],
                afterStats[i][5] - beforeStats[i][5],
                beforeStats[i][6],
                rmse[i] < 0 ? "n/a" : rmse[i].ToString("F2")));
            sb.AppendLine(String.Format("{0,-26} RGB before {1:F1},{2:F1},{3:F1}  after {4:F1},{5:F1},{6:F1}  size {7}x{8}",
                "", beforeStats[i][2], beforeStats[i][3], beforeStats[i][4],
                afterStats[i][2], afterStats[i][3], afterStats[i][4],
                afterStats[i][0], afterStats[i][1]));
        }
        if (skipped.Count > 0) sb.AppendLine("skipped (missing in After): " + string.Join(", ", skipped));
        sb.AppendLine("note: waves, boats, particles and time progression are dynamic; rely on visual inspection of the sheet.");
        File.WriteAllText(reportPath, sb.ToString(), Encoding.UTF8);
        sb.AppendLine("sheet: " + outPath);
        sb.AppendLine("report: " + reportPath);
        return sb.ToString();
    }

    static double[] Stats(string path) {
        using (var bmp = new Bitmap(path)) {
            var rect = new Rectangle(0, 0, bmp.Width, bmp.Height);
            var data = bmp.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            int stride = Math.Abs(data.Stride);
            byte[] buf = new byte[stride * bmp.Height];
            Marshal.Copy(data.Scan0, buf, 0, buf.Length);
            bmp.UnlockBits(data);
            double sr = 0, sg = 0, sb = 0, lum = 0, lum2 = 0;
            long total = (long)bmp.Width * bmp.Height;
            for (int y = 0; y < bmp.Height; y++) {
                int row = y * stride;
                for (int x = 0; x < bmp.Width; x++) {
                    int i = row + x * 4;
                    double b = buf[i], g = buf[i + 1], r = buf[i + 2];
                    double l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
                    sr += r; sg += g; sb += b; lum += l; lum2 += l * l;
                }
            }
            double m = lum / total;
            double sd = Math.Sqrt(Math.Max(0, lum2 / total - m * m));
            return new double[] { bmp.Width, bmp.Height, sr / total, sg / total, sb / total, m, sd };
        }
    }

    static double Rmse(string aPath, string bPath) {
        using (var A = new Bitmap(aPath)) using (var B = new Bitmap(bPath)) {
            if (A.Width != B.Width || A.Height != B.Height) return -1;
            var rect = new Rectangle(0, 0, A.Width, A.Height);
            var da = A.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var db = B.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            int sa = Math.Abs(da.Stride), sb = Math.Abs(db.Stride);
            byte[] ba = new byte[sa * A.Height];
            byte[] bb = new byte[sb * B.Height];
            Marshal.Copy(da.Scan0, ba, 0, ba.Length);
            Marshal.Copy(db.Scan0, bb, 0, bb.Length);
            A.UnlockBits(da); B.UnlockBits(db);
            double sum = 0;
            long total = (long)A.Width * A.Height;
            for (int y = 0; y < A.Height; y++) {
                int ra = y * sa, rb = y * sb;
                for (int x = 0; x < A.Width; x++) {
                    int ia = ra + x * 4, ib = rb + x * 4;
                    double la = 0.2126 * ba[ia + 2] + 0.7152 * ba[ia + 1] + 0.0722 * ba[ia];
                    double lb = 0.2126 * bb[ib + 2] + 0.7152 * bb[ib + 1] + 0.0722 * bb[ib];
                    double d = la - lb;
                    sum += d * d;
                }
            }
            return Math.Sqrt(sum / total);
        }
    }

    static void SaveSheet(string outPath, string[] names, string[] beforePaths, string[] afterPaths, double[][] beforeStats, double[][] afterStats, double[] rmse, int cellW, int cellH) {
        int gap = 10, header = 26;
        int rowW = cellW * 3 + gap * 4;
        int rowH = cellH + header + gap;
        int W = rowW, H = gap + names.Length * rowH;
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp)) {
            g.Clear(Color.FromArgb(18, 20, 26));
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
            using (var font = new Font("Segoe UI", 11f, FontStyle.Bold))
            using (var brush = new SolidBrush(Color.FromArgb(230, 236, 245)))
            using (var dim = new SolidBrush(Color.FromArgb(160, 170, 185))) {
                for (int i = 0; i < names.Length; i++) {
                    int y = gap + i * rowH;
                    string rm = rmse[i] < 0 ? "n/a" : rmse[i].ToString("F2");
                    string head = String.Format("{0}   |   lum {1:F1} -> {2:F1}   |   RMSE {3}", names[i], beforeStats[i][5], afterStats[i][5], rm);
                    g.DrawString(head, font, brush, gap, y + 3);
                    int imgY = y + header;
                    DrawFit(g, beforePaths[i], gap, imgY, cellW, cellH);
                    DrawFit(g, afterPaths[i], gap * 2 + cellW, imgY, cellW, cellH);
                    DrawDiff(g, beforePaths[i], afterPaths[i], gap * 3 + cellW * 2, imgY, cellW, cellH);
                    g.DrawString("BEFORE", font, dim, gap + 4, imgY + cellH - 20);
                    g.DrawString("AFTER", font, dim, gap * 2 + cellW + 4, imgY + cellH - 20);
                    g.DrawString("DIFF x4", font, dim, gap * 3 + cellW * 2 + 4, imgY + cellH - 20);
                }
            }
            bmp.Save(outPath, ImageFormat.Png);
        }
    }

    static void DrawFit(Graphics g, string path, int x, int y, int w, int h) {
        using (var img = Image.FromFile(path)) {
            double s = Math.Min((double)w / img.Width, (double)h / img.Height);
            int dw = (int)Math.Round(img.Width * s), dh = (int)Math.Round(img.Height * s);
            g.DrawImage(img, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh);
        }
    }

    static void DrawDiff(Graphics g, string aPath, string bPath, int x, int y, int w, int h) {
        using (var A = new Bitmap(aPath)) using (var B = new Bitmap(bPath)) {
            if (A.Width != B.Width || A.Height != B.Height) {
                using (var bg = new SolidBrush(Color.FromArgb(40, 42, 50))) g.FillRectangle(bg, x, y, w, h);
                return;
            }
            var rect = new Rectangle(0, 0, A.Width, A.Height);
            var da = A.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var db = B.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            int sa = Math.Abs(da.Stride), sb = Math.Abs(db.Stride);
            byte[] ba = new byte[sa * A.Height];
            byte[] bb = new byte[sb * B.Height];
            Marshal.Copy(da.Scan0, ba, 0, ba.Length);
            Marshal.Copy(db.Scan0, bb, 0, bb.Length);
            A.UnlockBits(da); B.UnlockBits(db);
            using (var diff = new Bitmap(A.Width, A.Height, PixelFormat.Format32bppArgb)) {
                var dd = diff.LockBits(rect, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                int sd = Math.Abs(dd.Stride);
                byte[] bd = new byte[sd * A.Height];
                for (int yy = 0; yy < A.Height; yy++) {
                    int ra = yy * sa, rb = yy * sb, rd = yy * sd;
                    for (int xx = 0; xx < A.Width; xx++) {
                        int ia = ra + xx * 4, ib = rb + xx * 4, id = rd + xx * 4;
                        for (int c = 0; c < 3; c++) {
                            int d = Math.Abs(ba[ia + c] - bb[ib + c]) * 4;
                            bd[id + c] = (byte)(d > 255 ? 255 : d);
                        }
                        bd[id + 3] = 255;
                    }
                }
                Marshal.Copy(bd, 0, dd.Scan0, bd.Length);
                diff.UnlockBits(dd);
                double s = Math.Min((double)w / diff.Width, (double)h / diff.Height);
                int dw = (int)Math.Round(diff.Width * s), dh = (int)Math.Round(diff.Height * s);
                g.DrawImage(diff, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh);
            }
        }
    }
}
'@
Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing

Write-Output ([CaptureCompare]::Run($outPath, $reportPath, $beforeDir, $afterDir, $CellWidth))
