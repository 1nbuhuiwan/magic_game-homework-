using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
using System.IO;
using System.Text;

// Slices pose sheets into 64x64 sprite frames for one character.
//
//   - the magenta screen is keyed by hue, so the ground shadow the model
//     paints under the figures disappears with the background
//   - the sheet is cut into N cells by finding the empty column bands that
//     separate the figures
//   - every frame only draws the components that belong to its own cell, so
//     a neighbouring figure can never bleed in
//   - one scale per sheet, driven by the tallest cell on that sheet, so all
//     actions end up the same size on screen
//   - every frame is bottom aligned to one baseline and centred on x = target/2
//   - every frame of the character is mapped onto ONE shared palette
//   - adds a 1px #1E1826 outline
public static class SheetSlicer
{
    static int[] ReadPixels(Bitmap src)
    {
        int w = src.Width, h = src.Height;
        using (Bitmap tmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
        {
            using (Graphics g = Graphics.FromImage(tmp)) g.DrawImage(src, 0, 0);
            Rectangle rect = new Rectangle(0, 0, w, h);
            BitmapData bd = tmp.LockBits(rect, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            int stride = bd.Stride;
            int[] px = new int[w * h * 4];
            byte[] row = new byte[stride];
            for (int y = 0; y < h; y++)
            {
                System.Runtime.InteropServices.Marshal.Copy(bd.Scan0 + y * stride, row, 0, stride);
                for (int x = 0; x < w; x++)
                {
                    int o = (x + y * w) * 4;
                    px[o] = row[x * 4 + 2];
                    px[o + 1] = row[x * 4 + 1];
                    px[o + 2] = row[x * 4];
                    px[o + 3] = row[x * 4 + 3];
                }
            }
            tmp.UnlockBits(bd);
            return px;
        }
    }

    static void WritePixels(Bitmap dst, int[] px, int w, int h)
    {
        Rectangle rect = new Rectangle(0, 0, w, h);
        BitmapData bd = dst.LockBits(rect, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        int stride = bd.Stride;
        byte[] row = new byte[stride];
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                int o = (x + y * w) * 4;
                row[x * 4] = (byte)px[o + 2];
                row[x * 4 + 1] = (byte)px[o + 1];
                row[x * 4 + 2] = (byte)px[o];
                row[x * 4 + 3] = (byte)px[o + 3];
            }
            System.Runtime.InteropServices.Marshal.Copy(row, 0, bd.Scan0 + y * stride, stride);
        }
        dst.UnlockBits(bd);
    }

    // The magenta screen, keyed by hue so that even a dark shadow cast on it
    // still reads as magenta. Brightness must not matter here.
    static bool IsKey(int r, int g, int b)
    {
        return (r - g >= 12) && (b - g >= 12);
    }

    // Screen-like also covers the pale pink blend that runs next to a cell
    // separator line. Such a blend is lighter than the pure screen but still
    // carries the screen hue; treating it as background keeps the separator
    // out of the character.
    static bool IsScreenLike(int r, int g, int b)
    {
        if (IsKey(r, g, b)) return true;
        if (r >= 150 && b >= 150 && (r - g) >= 15 && (b - g) >= 10) return true;
        return false;
    }

    public struct Box
    {
        public int minX, minY, maxX, maxY, area;
        public int cx;
    }

    public struct Comp
    {
        public Box box;
        public int id;
    }

    // horizontal gap between two boxes, 0 when they touch or overlap
    static int BoxGap(Box a, Box b)
    {
        if (a.maxX < b.minX) return b.minX - a.maxX;
        if (b.maxX < a.minX) return a.minX - b.maxX;
        return 0;
    }

    // vertical gap between two boxes, 0 when they touch or overlap
    static int BoxVGap(Box a, Box b)
    {
        if (a.maxY < b.minY) return b.minY - a.maxY;
        if (b.maxY < a.minY) return a.minY - b.maxY;
        return 0;
    }

    // 8 connected component labelling over foreground pixels.
    static List<Comp> Components(bool[] fg, int w, int h, out int[] label)
    {
        label = new int[w * h];
        for (int i = 0; i < w * h; i++) label[i] = -1;
        List<Comp> comps = new List<Comp>();
        int[] stack = new int[w * h];
        int id = 0;
        for (int s = 0; s < w * h; s++)
        {
            if (!fg[s] || label[s] >= 0) continue;
            int sp = 0; stack[sp++] = s; label[s] = id;
            Box b = new Box(); b.minX = w; b.minY = h; b.maxX = -1; b.maxY = -1; b.area = 0; b.cx = 0;
            while (sp > 0)
            {
                int i = stack[--sp];
                int x = i % w, y = i / w;
                b.area++;
                if (x < b.minX) b.minX = x;
                if (x > b.maxX) b.maxX = x;
                if (y < b.minY) b.minY = y;
                if (y > b.maxY) b.maxY = y;
                for (int dy = -1; dy <= 1; dy++)
                {
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        if (dx == 0 && dy == 0) continue;
                        int nx = x + dx, ny = y + dy;
                        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
                        int ni = nx + ny * w;
                        if (!fg[ni] || label[ni] >= 0) continue;
                        label[ni] = id;
                        stack[sp++] = ni;
                    }
                }
            }
            b.cx = (b.minX + b.maxX) / 2;
            Comp c = new Comp(); c.box = b; c.id = id;
            comps.Add(c);
            id++;
        }
        return comps;
    }

    // Cut the sheet into N column bands.
    //
    // Figures in a pose sheet are separated by empty column bands. Those bands
    // are found first; if there are more bands than cells the closest bands
    // are merged, if there are fewer the widest band is split in half.
    struct Band { public int x0, x1; }

    static List<Band> SplitColumns(bool[] fg, int w, int h, int n)
    {
        int[] colCount = new int[w];
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                if (fg[x + y * w]) colCount[x]++;

        List<Band> bands = new List<Band>();
        int sx = 0;
        while (sx < w)
        {
            if (colCount[sx] == 0) { sx++; continue; }
            int x0 = sx;
            while (sx < w && colCount[sx] > 0) sx++;
            Band b = new Band(); b.x0 = x0; b.x1 = sx - 1;
            bands.Add(b);
        }

        // merge the closest bands until there are n of them
        while (bands.Count > n)
        {
            int bestGap = int.MaxValue, bestAt = -1;
            for (int i = 0; i < bands.Count - 1; i++)
            {
                int gap = bands[i + 1].x0 - bands[i].x1;
                if (gap < bestGap) { bestGap = gap; bestAt = i; }
            }
            if (bestAt < 0) break;
            Band merged = new Band();
            merged.x0 = bands[bestAt].x0;
            merged.x1 = bands[bestAt + 1].x1;
            bands[bestAt] = merged;
            bands.RemoveAt(bestAt + 1);
        }

        // split the widest bands until there are n of them
        while (bands.Count < n)
        {
            int best = -1, bestW = -1;
            for (int i = 0; i < bands.Count; i++)
            {
                int bw = bands[i].x1 - bands[i].x0;
                if (bw > bestW) { bestW = bw; best = i; }
            }
            if (best < 0) break;
            int mid = (bands[best].x0 + bands[best].x1) / 2;
            Band a = new Band(); a.x0 = bands[best].x0; a.x1 = mid;
            Band b = new Band(); b.x0 = mid + 1; b.x1 = bands[best].x1;
            bands[best] = a;
            bands.Insert(best + 1, b);
        }
        return bands;
    }

    static int[] BuildPalette(List<int[]> frames, int maxColors)
    {
        Dictionary<int, int> freq = new Dictionary<int, int>();
        foreach (int[] fr in frames)
        {
            for (int i = 0; i < fr.Length; i += 4)
            {
                if (fr[i + 3] == 0) continue;
                int key = (fr[i] << 16) | (fr[i + 1] << 8) | fr[i + 2];
                int c; freq.TryGetValue(key, out c); freq[key] = c + 1;
            }
        }
        List<int> colors = new List<int>();
        foreach (var kv in freq) colors.Add(kv.Key);
        if (colors.Count <= maxColors) return colors.ToArray();

        List<int> byFreq = new List<int>(colors);
        byFreq.Sort(delegate(int a, int b) { return freq[b].CompareTo(freq[a]); });
        List<int> centers = new List<int>();
        for (int i = 0; i < maxColors; i++) centers.Add(byFreq[i]);

        List<int> pts = new List<int>();
        List<int> ptFreq = new List<int>();
        foreach (var kv in freq) { pts.Add(kv.Key); ptFreq.Add(kv.Value); }

        int[] assign = new int[pts.Count];
        for (int iter = 0; iter < 14; iter++)
        {
            for (int i = 0; i < pts.Count; i++)
            {
                int p = pts[i];
                int pr = (p >> 16) & 0xFF, pg = (p >> 8) & 0xFF, pb = p & 0xFF;
                int best = 0; double bestD = double.MaxValue;
                for (int c = 0; c < centers.Count; c++)
                {
                    int cc = centers[c];
                    int dr = pr - ((cc >> 16) & 0xFF);
                    int dg = pg - ((cc >> 8) & 0xFF);
                    int db = pb - (cc & 0xFF);
                    double d = 0.299 * dr * dr + 0.587 * dg * dg + 0.114 * db * db;
                    if (d < bestD) { bestD = d; best = c; }
                }
                assign[i] = best;
            }
            for (int c = 0; c < centers.Count; c++)
            {
                int sr = 0, sg = 0, sb = 0, sw = 0;
                for (int i = 0; i < pts.Count; i++)
                {
                    if (assign[i] != c) continue;
                    int p = pts[i];
                    int f = ptFreq[i];
                    sr += ((p >> 16) & 0xFF) * f;
                    sg += ((p >> 8) & 0xFF) * f;
                    sb += (p & 0xFF) * f;
                    sw += f;
                }
                if (sw == 0) continue;
                centers[c] = ((sr / sw) << 16) | ((sg / sw) << 8) | (sb / sw);
            }
        }
        return centers.ToArray();
    }

    static void MapToPalette(int[] px, int[] palette)
    {
        for (int i = 0; i < px.Length; i += 4)
        {
            if (px[i + 3] == 0) continue;
            int pr = px[i], pg = px[i + 1], pb = px[i + 2];
            int best = 0; double bestD = double.MaxValue;
            for (int c = 0; c < palette.Length; c++)
            {
                int cc = palette[c];
                int dr = pr - ((cc >> 16) & 0xFF);
                int dg = pg - ((cc >> 8) & 0xFF);
                int db = pb - (cc & 0xFF);
                double d = 0.299 * dr * dr + 0.587 * dg * dg + 0.114 * db * db;
                if (d < bestD) { bestD = d; best = c; }
            }
            int bc = palette[best];
            px[i] = (bc >> 16) & 0xFF;
            px[i + 1] = (bc >> 8) & 0xFF;
            px[i + 2] = bc & 0xFF;
        }
    }

    // Distance (chamfer, 10 = one pixel) from every pixel to the nearest
    // solid pixel. Used for the outline and for the debris test.
    static int[] ChamferDist(bool[] solid, int w, int h)
    {
        int INF = 1 << 28;
        int[] dist = new int[w * h];
        for (int i = 0; i < w * h; i++) dist[i] = solid[i] ? 0 : INF;

        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                int i = x + y * w;
                int d = dist[i];
                if (x > 0 && dist[i - 1] + 10 < d) d = dist[i - 1] + 10;
                if (y > 0 && dist[i - w] + 10 < d) d = dist[i - w] + 10;
                if (x > 0 && y > 0 && dist[i - w - 1] + 14 < d) d = dist[i - w - 1] + 14;
                if (x < w - 1 && y > 0 && dist[i - w + 1] + 14 < d) d = dist[i - w + 1] + 14;
                dist[i] = d;
            }
        }
        for (int y = h - 1; y >= 0; y--)
        {
            for (int x = w - 1; x >= 0; x--)
            {
                int i = x + y * w;
                int d = dist[i];
                if (x < w - 1 && dist[i + 1] + 10 < d) d = dist[i + 1] + 10;
                if (y < h - 1 && dist[i + w] + 10 < d) d = dist[i + w] + 10;
                if (x < w - 1 && y < h - 1 && dist[i + w + 1] + 14 < d) d = dist[i + w + 1] + 14;
                if (x > 0 && y < h - 1 && dist[i + w - 1] + 14 < d) d = dist[i + w - 1] + 14;
                dist[i] = d;
            }
        }
        return dist;
    }

    // Moves every opaque pixel down by `delta` rows, clearing the rows the
    // silhouette vacates.
    static void ShiftDown(int[] px, int w, int h, int delta)
    {
        if (delta == 0) return;
        int[] buf = new int[px.Length];
        System.Array.Copy(px, buf, px.Length);
        for (int i = 0; i < px.Length; i++) px[i] = 0;
        for (int y = 0; y < h; y++)
        {
            int ny = y + delta;
            if (ny < 0 || ny >= h) continue;
            for (int x = 0; x < w; x++)
            {
                int o = (x + y * w) * 4;
                if (buf[o + 3] == 0) continue;
                int no = (x + ny * w) * 4;
                px[no] = buf[o]; px[no + 1] = buf[o + 1]; px[no + 2] = buf[o + 2]; px[no + 3] = buf[o + 3];
            }
        }
    }

    // Moves every opaque pixel sideways by `delta` columns.
    static void ShiftX(int[] px, int w, int h, int delta)
    {
        if (delta == 0) return;
        int[] buf = new int[px.Length];
        System.Array.Copy(px, buf, px.Length);
        for (int i = 0; i < px.Length; i++) px[i] = 0;
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                int o = (x + y * w) * 4;
                if (buf[o + 3] == 0) continue;
                int nx = x + delta;
                if (nx < 0 || nx >= w) continue;
                int no = (nx + y * w) * 4;
                px[no] = buf[o]; px[no + 1] = buf[o + 1]; px[no + 2] = buf[o + 2]; px[no + 3] = buf[o + 3];
            }
        }
    }

    // The horizontal centre of the feet, used as the body axis.
    //
    // The centre of the whole bounding box is not the body axis: a frame in
    // which the character raises a book to one side has a lopsided bounding
    // box, and centring that box would move the body away from the axis.
    // The lower band of the silhouette is the legs and the hem, and those are
    // always symmetric around the spine, so their centre is the axis.
    static int BodyAxis(int[] px, int w, int h, int bottom, int top)
    {
        if (bottom < 0 || top < 0) return w / 2;
        int height = bottom - top + 1;
        int band = Math.Max(2, height / 8);
        int y0 = bottom - band + 1;
        if (y0 < 0) y0 = 0;
        long sum = 0;
        int count = 0;
        for (int y = y0; y <= bottom; y++)
        {
            for (int x = 0; x < w; x++)
            {
                if (px[(x + y * w) * 4 + 3] == 0) continue;
                sum += x;
                count++;
            }
        }
        if (count == 0) return w / 2;
        return (int)(sum / count);
    }

    // Adds an outline of the given thickness around the silhouette. The colour
    // is the project standard #1E1826.
    //
    // The distance to the silhouette is measured with a chamfer transform so
    // the outline follows the shape instead of forming a square halo.
    static void AddOutline(int[] px, int w, int h, int thickness)
    {
        bool[] solid = new bool[w * h];
        for (int i = 0; i < w * h; i++) solid[i] = px[i * 4 + 3] > 0;

        int[] dist = ChamferDist(solid, w, h);
        int limit = thickness * 10;
        for (int i = 0; i < w * h; i++)
        {
            if (solid[i]) continue;
            if (dist[i] > limit) continue;
            int o = i * 4;
            px[o] = 0x1E; px[o + 1] = 0x18; px[o + 2] = 0x26; px[o + 3] = 255;
        }
        for (int i = 0; i < w * h; i++)
        {
            int o = i * 4;
            if (px[o + 3] < 128) { px[o] = 0; px[o + 1] = 0; px[o + 2] = 0; px[o + 3] = 0; }
            else px[o + 3] = 255;
        }
    }

    // Removes isolated pixels: a filled pixel that is surrounded by ONE single
    // colour on at least three of its four sides becomes that colour. This
    // clears the speckle that palette quantization leaves on flat areas while
    // leaving busy areas alone, so small facial features survive.
    static void Despeckle(int[] px, int w, int h)
    {
        int[] copy = new int[px.Length];
        System.Array.Copy(px, copy, px.Length);
        for (int y = 1; y < h - 1; y++)
        {
            for (int x = 1; x < w - 1; x++)
            {
                int i = x + y * w;
                if (copy[i * 4 + 3] == 0) continue;
                int c = copy[i * 4] << 16 | copy[i * 4 + 1] << 8 | copy[i * 4 + 2];
                // only opaque neighbours may vote, transparent pixels must not
                // be read as black or they would inject an off palette colour
                int[] nb = new int[4];
                int nv = 0;
                int[] offs = new int[] { -1, 1, -w, w };
                bool sameAsSelf = false;
                for (int k = 0; k < 4; k++)
                {
                    int ni = i + offs[k];
                    if (ni < 0 || ni >= copy.Length / 4) continue;
                    if (copy[ni * 4 + 3] == 0) continue;
                    int nc = copy[ni * 4] << 16 | copy[ni * 4 + 1] << 8 | copy[ni * 4 + 2];
                    if (nc == c) { sameAsSelf = true; break; }
                    nb[nv++] = nc;
                }
                if (sameAsSelf) continue;
                int best = 0, bestN = 0;
                for (int k = 0; k < nv; k++)
                {
                    int n = 0;
                    for (int m = 0; m < nv; m++) if (nb[m] == nb[k]) n++;
                    if (n > bestN) { bestN = n; best = nb[k]; }
                }
                if (bestN < 3) continue;
                px[i * 4] = (best >> 16) & 0xFF;
                px[i * 4 + 1] = (best >> 8) & 0xFF;
                px[i * 4 + 2] = best & 0xFF;
            }
        }
    }

    class SheetData
    {
        public int[] px;
        public int w, h;
        public int[] label;
        public List<Comp> comps;
        public List<Band> bands;
    }

    static SheetData LoadSheet(string path, int n)
    {
        using (Bitmap src = new Bitmap(path))
        {
            SheetData sd = new SheetData();
            sd.w = src.Width; sd.h = src.Height;
            sd.px = ReadPixels(src);

            RemoveCellDividers(sd.px, sd.w, sd.h);
            RemoveDarkDividers(sd.px, sd.w, sd.h);
            RemoveEdgeLeftovers(sd.px, sd.w, sd.h);

            bool[] fg = new bool[sd.w * sd.h];
            for (int i = 0; i < sd.w * sd.h; i++)
            {
                int o = i * 4;
                fg[i] = !IsKey(sd.px[o], sd.px[o + 1], sd.px[o + 2]);
            }
            sd.comps = Components(fg, sd.w, sd.h, out sd.label);
            sd.bands = SplitColumns(fg, sd.w, sd.h, n);
            return sd;
        }
    }

    // The model sometimes draws a vertical separator line between the cells of
    // a pose sheet. Such a line runs the full height of the image and would
    // glue two cells into one component, so it is painted over with the
    // screen colour.
    //
    // The test must be "foreground over essentially the whole height". A
    // figure that fills 93% of the sheet height would also pass a 90% test,
    // and painting such a column with the screen colour would cut a hole
    // through the character.
    static void RemoveCellDividers(int[] px, int w, int h)
    {
        for (int x = 0; x < w; x++)
        {
            int solid = 0;
            for (int y = 0; y < h; y++)
            {
                int o = (x + y * w) * 4;
                if (!IsKey(px[o], px[o + 1], px[o + 2])) solid++;
            }
            if (solid < h - 4) continue;
            for (int y = 0; y < h; y++)
            {
                int o = (x + y * w) * 4;
                px[o] = 0xFF; px[o + 1] = 0x00; px[o + 2] = 0xFF; px[o + 3] = 255;
            }
        }
    }

    // The separator between two cells is not always drawn in the screen
    // colour; the model also draws it as a thin dark bar that runs from the
    // top of the sheet to the bottom. Such a bar would be read as a figure
    // and would either glue two cells together or show up as its own cell.
    //
    // A separator column is recognised by three traits at once:
    //   - it carries almost no bright pixel, so no skin, hair or cloth shows
    //     up in it
    //   - it covers most of the sheet height
    //   - its dark pixels reach both the top and the bottom of the sheet
    // A column of the figure itself fails the last test, because the figure
    // always leaves a margin above the head and below the boots.
    static void RemoveDarkDividers(int[] px, int w, int h)
    {
        for (int x = 0; x < w; x++)
        {
            int dark = 0;
            int minY = -1, maxY = -1;
            for (int y = 0; y < h; y++)
            {
                int o = (x + y * w) * 4;
                int r = px[o], g = px[o + 1], b = px[o + 2];
                if (IsKey(r, g, b)) continue;
                int mx = r > g ? r : g;
                if (b > mx) mx = b;
                if (mx > 130) continue;
                dark++;
                if (minY < 0) minY = y;
                maxY = y;
            }
            if (dark < h * 80 / 100) continue;
            if (minY > h / 25) continue;
            if (maxY < h * 96 / 100) continue;
            for (int y = 0; y < h; y++)
            {
                int o = (x + y * w) * 4;
                px[o] = 0xFF; px[o + 1] = 0x00; px[o + 2] = 0xFF; px[o + 3] = 255;
            }
        }
    }

    // After the separators are painted out the sheet still carries leftovers:
    // a narrow strip of separator that only covered part of the height, and
    // the dark frame the model draws around the sheet. Those leftovers would
    // be read as extra cells, so they are painted out as well.
    //
    // A leftover is either very narrow, or it touches the sheet border and
    // carries no bright pixel at all. A real cell always contains bright
    // pixels (hair, skin, cloth) and is far wider than a separator.
    static void RemoveEdgeLeftovers(int[] px, int w, int h)
    {
        int[] colCount = new int[w];
        int[] colBright = new int[w];
        for (int x = 0; x < w; x++)
        {
            for (int y = 0; y < h; y++)
            {
                int o = (x + y * w) * 4;
                int r = px[o], g = px[o + 1], b = px[o + 2];
                if (IsKey(r, g, b)) continue;
                colCount[x]++;
                int mx = r > g ? r : g;
                if (b > mx) mx = b;
                if (mx > 130) colBright[x]++;
            }
        }

        int x0 = 0;
        while (x0 < w)
        {
            if (colCount[x0] == 0) { x0++; continue; }
            int sx = x0;
            int bright = 0;
            while (x0 < w && colCount[x0] > 0)
            {
                bright += colBright[x0];
                x0++;
            }
            int width = x0 - sx;
            bool touchesEdge = sx <= 2 || x0 >= w - 2;
            bool junk = width <= 24 || (touchesEdge && bright == 0);
            if (!junk) continue;
            for (int x = sx; x < x0; x++)
            {
                for (int y = 0; y < h; y++)
                {
                    int o = (x + y * w) * 4;
                    px[o] = 0xFF; px[o + 1] = 0x00; px[o + 2] = 0xFF; px[o + 3] = 255;
                }
            }
        }
    }

    public static string SliceAll(string[] sheets, string[] actions, int[] cellCounts,
                                  string outDir, int target, int margin, int maxColors,
                                  double minAreaRatio, bool alignToBaseline, int outline)
    {
        if (sheets.Length != actions.Length || sheets.Length != cellCounts.Length)
            return "ERROR: sheets / actions / cellCounts length mismatch";

        StringBuilder log = new StringBuilder();
        List<SheetData> data = new List<SheetData>();
        List<Box> cellBox = new List<Box>();
        List<List<int>> cellComps = new List<List<int>>();

        for (int s = 0; s < sheets.Length; s++)
        {
            SheetData sd = LoadSheet(sheets[s], cellCounts[s]);
            data.Add(sd);

            for (int i = 0; i < cellCounts[s]; i++)
            {
                Band band = sd.bands[i];
                List<int> ids = new List<int>();
                foreach (Comp c in sd.comps)
                {
                    if (c.box.maxX < band.x0 || c.box.minX > band.x1) continue;
                    ids.Add(c.id);
                }

                // the body is the biggest component in the cell
                int mainId = -1; int biggest = 0;
                foreach (int id in ids)
                {
                    int a = sd.comps[id].box.area;
                    if (a > biggest) { biggest = a; mainId = id; }
                }
                Box mainBox = mainId >= 0 ? sd.comps[mainId].box : new Box();

                // keep everything that belongs to the figure: big parts always,
                // small parts only when they touch the body (the thorn crown,
                // a loose hair strand, a dropped book). A speck that floats
                // away from the body is debris and gets dropped.
                //
                // The touch test is a real pixel distance, measured with a
                // chamfer transform from the body mask, so a floating moon
                // fragment far to the left of the figure is dropped while the
                // crown resting on the head survives.
                List<int> keep = new List<int>();
                int mainH = mainBox.maxY - mainBox.minY;
                bool[] bodyMask = new bool[sd.w * sd.h];
                for (int bi = 0; bi < sd.w * sd.h; bi++)
                    if (sd.label[bi] == mainId) bodyMask[bi] = true;
                int[] bodyDist = ChamferDist(bodyMask, sd.w, sd.h);
                int touchLimit = Math.Max(6, mainH / 30) * 10;

                foreach (int id in ids)
                {
                    Box cb = sd.comps[id].box;
                    if (id == mainId) { keep.Add(id); continue; }
                    // a hair thin strip that runs the full height of the sheet
                    // is a separator line between two cells, not part of the
                    // character
                    int stripW = cb.maxX - cb.minX + 1;
                    int stripH = cb.maxY - cb.minY + 1;
                    if (stripW <= 8 && stripH > sd.h * 3 / 4) continue;
                    if (cb.area >= biggest * minAreaRatio) { keep.Add(id); continue; }
                    int minDist = int.MaxValue;
                    for (int y = cb.minY; y <= cb.maxY; y++)
                    {
                        for (int x = cb.minX; x <= cb.maxX; x++)
                        {
                            if (x < 0 || y < 0 || x >= sd.w || y >= sd.h) continue;
                            if (sd.label[y * sd.w + x] != id) continue;
                            int d = bodyDist[y * sd.w + x];
                            if (d < minDist) minDist = d;
                        }
                    }
                    if (minDist <= touchLimit) keep.Add(id);
                }
                if (keep.Count == 0 && ids.Count > 0) keep.Add(mainId);
                cellComps.Add(keep);

                Box b = new Box(); b.minX = sd.w; b.minY = sd.h; b.maxX = -1; b.maxY = -1; b.area = 0; b.cx = 0;
                foreach (int id in keep)
                {
                    Box cb = sd.comps[id].box;
                    b.minX = Math.Min(b.minX, cb.minX);
                    b.minY = Math.Min(b.minY, cb.minY);
                    b.maxX = Math.Max(b.maxX, cb.maxX);
                    b.maxY = Math.Max(b.maxY, cb.maxY);
                    b.area += cb.area;
                }
                if (b.maxX < 0) { b.minX = 0; b.minY = 0; b.maxX = 0; b.maxY = 0; b.area = 0; b.cx = 0; }
                else b.cx = (b.minX + b.maxX) / 2;
                cellBox.Add(b);
            }
        }

        // one scale per sheet, driven by the tallest cell on that sheet.
        // The silhouette leaves one row free at the bottom so that the outline
        // can land exactly on the last row, and one row free at the top.
        int inner = target - 2 * outline;
        double[] sheetScale = new double[sheets.Length];
        int boxBase = 0;
        for (int s = 0; s < sheets.Length; s++)
        {
            int maxH = 1;
            for (int i = 0; i < cellCounts[s]; i++)
            {
                Box b = cellBox[boxBase + i];
                int bh = b.maxY - b.minY + 1;
                if (bh > maxH) maxH = bh;
            }
            sheetScale[s] = (double)inner / maxH;
            boxBase += cellCounts[s];
        }

        List<int[]> frames = new List<int[]>();
        boxBase = 0;
        for (int s = 0; s < sheets.Length; s++)
        {
            SheetData sd = data[s];
            for (int i = 0; i < cellCounts[s]; i++)
            {
                Box c = cellBox[boxBase + i];
                List<int> mineIds = cellComps[boxBase + i];
                int bw = c.maxX - c.minX + 1, bh = c.maxY - c.minY + 1;
                double sc = sheetScale[s];
                if (bw * sc > inner) sc = (double)inner / bw;
                int dw = (int)Math.Round(bw * sc), dh = (int)Math.Round(bh * sc);
                if (dw < 1) dw = 1;
                if (dh < 1) dh = 1;
                int offX = (target - dw) / 2;
                // the outline is added around the silhouette afterwards, so the
                // silhouette has to end `outline` rows above the last row for
                // the outline to sit exactly on the bottom edge
                int offY = alignToBaseline ? target - outline - dh : (target - dh) / 2;
                if (offY < 0) offY = 0;
                if (offY + dh > target) offY = target - dh;

                bool[] mine = new bool[sd.comps.Count];
                foreach (int id in mineIds) if (id >= 0 && id < mine.Length) mine[id] = true;

                int[] f = new int[target * target * 4];
                for (int y = 0; y < dh; y++)
                {
                    // proportional source band, so no pixel is dropped and the
                    // whole source cell is covered exactly once
                    int sy0 = c.minY + (int)((long)y * bh / dh);
                    int sy1 = c.minY + (int)((long)(y + 1) * bh / dh);
                    if (sy1 <= sy0) sy1 = sy0 + 1;
                    if (sy1 > c.maxY + 1) sy1 = c.maxY + 1;
                    for (int x = 0; x < dw; x++)
                    {
                        int sx0 = c.minX + (int)((long)x * bw / dw);
                        int sx1 = c.minX + (int)((long)(x + 1) * bw / dw);
                        if (sx1 <= sx0) sx1 = sx0 + 1;
                        if (sx1 > c.maxX + 1) sx1 = c.maxX + 1;

                        // Area average over the source block.
                        //
                        // Voting per pixel picked one arbitrary source colour
                        // and produced noise; averaging keeps flat cel areas
                        // flat and the palette pass afterwards turns the
                        // smooth average back into hard cel bands.
                        int fg = 0, total = 0;
                        long sr = 0, sg = 0, sb = 0;
                        for (int sy = sy0; sy < sy1; sy++)
                        {
                            for (int sx = sx0; sx < sx1; sx++)
                            {
                                total++;
                                if (sx < 0 || sy < 0 || sx >= sd.w || sy >= sd.h) continue;
                                int lab = sd.label[sy * sd.w + sx];
                                if (lab < 0 || lab >= mine.Length || !mine[lab]) continue;
                                int so = (sx + sy * sd.w) * 4;
                                int r = sd.px[so], g = sd.px[so + 1], b = sd.px[so + 2];
                                if (IsKey(r, g, b)) continue;
                                fg++;
                                sr += r; sg += g; sb += b;
                            }
                        }
                        if (fg == 0) continue;
                        // coverage gate: only blocks that are mostly character
                        // become opaque, so the silhouette stays crisp
                        if (fg * 2 < total) continue;

                        int pr2 = (int)(sr / fg), pg2 = (int)(sg / fg), pb2 = (int)(sb / fg);
                        int dofs = (offX + x + (offY + y) * target) * 4;
                        f[dofs] = pr2; f[dofs + 1] = pg2; f[dofs + 2] = pb2; f[dofs + 3] = 255;
                        // kill magenta spill on anti aliased edges
                        if (pb2 - pg2 > 6 && pr2 - pg2 > 6)
                        {
                            if (pb2 > pg2) f[dofs + 2] = (byte)(pg2 + (int)((pb2 - pg2) * 0.30));
                            if (pr2 > pg2) f[dofs] = (byte)(pg2 + (int)((pr2 - pg2) * 0.30));
                        }
                    }
                }
                // The coverage gate can drop the bottom row of a cell when the
                // figure ends in a narrow part, which would leave the feet a
                // couple of pixels above the shared baseline. Slide the
                // rendered silhouette so its lowest pixel sits exactly on the
                // baseline; the outline then lands on the last row.
                int bottom = -1, top = -1;
                for (int y = 0; y < target && top < 0; y++)
                {
                    for (int x = 0; x < target; x++)
                    {
                        if (f[(x + y * target) * 4 + 3] == 0) continue;
                        top = y;
                        break;
                    }
                }
                for (int y = target - 1; y >= 0 && bottom < 0; y--)
                {
                    for (int x = 0; x < target; x++)
                    {
                        if (f[(x + y * target) * 4 + 3] == 0) continue;
                        bottom = y;
                        break;
                    }
                }
                int wantBottom = target - 1 - outline;
                if (bottom >= 0 && bottom != wantBottom)
                {
                    int delta = wantBottom - bottom;
                    if (top + delta >= 0) ShiftDown(f, target, target, delta);
                }

                // Slide the silhouette so the body axis sits on the middle of
                // the canvas. Centring the bounding box would move the body
                // off axis in a frame where the character holds the book out
                // to one side.
                int axis = BodyAxis(f, target, target, wantBottom, top);
                int want = target / 2;
                if (axis != want)
                {
                    int minX = target, maxX = -1;
                    for (int y = 0; y < target; y++)
                    {
                        for (int x = 0; x < target; x++)
                        {
                            if (f[(x + y * target) * 4 + 3] == 0) continue;
                            if (x < minX) minX = x;
                            if (x > maxX) maxX = x;
                            break;
                        }
                    }
                    int dx = want - axis;
                    if (dx + minX >= 0 && dx + maxX < target) ShiftX(f, target, target, dx);
                }

                frames.Add(f);
                log.AppendLine(actions[s] + "_" + i.ToString("00") + "  " + dw + "x" + dh + "@(" + offX + "," + offY + ")  src=(" + c.minX + "," + c.minY + ")-(" + c.maxX + "," + c.maxY + ")");
            }
            boxBase += cellCounts[s];
        }

        // one shared palette for the whole character. One slot is reserved for the
        // outline colour, so the frame never exceeds the 24 colour budget.
        if (maxColors > 0)
        {
            int[] pal = BuildPalette(frames, maxColors - 1);
            foreach (int[] fr in frames) MapToPalette(fr, pal);
        }

        if (!Directory.Exists(outDir)) Directory.CreateDirectory(outDir);
        int k = 0;
        for (int s = 0; s < sheets.Length; s++)
        {
            for (int i = 0; i < cellCounts[s]; i++)
            {
                Despeckle(frames[k], target, target);
                AddOutline(frames[k], target, target, outline);
                string path = Path.Combine(outDir, actions[s] + "_" + i.ToString("00") + ".png");
                using (Bitmap res = new Bitmap(target, target, PixelFormat.Format32bppArgb))
                {
                    WritePixels(res, frames[k], target, target);
                    res.Save(path, ImageFormat.Png);
                }
                k++;
            }
        }
        return "OK -> " + outDir + "\n" + log.ToString();
    }

    // Diagnostics: column occupancy profile of a sheet, so the cell layout can
    // be verified instead of guessed.
    public static string Analyze(string path)
    {
        using (Bitmap src = new Bitmap(path))
        {
            int w = src.Width, h = src.Height;
            int[] px = ReadPixels(src);
            int[] colCount = new int[w];
            for (int y = 0; y < h; y++)
            {
                for (int x = 0; x < w; x++)
                {
                    int o = (x + y * w) * 4;
                    if (!IsKey(px[o], px[o + 1], px[o + 2])) colCount[x]++;
                }
            }
            StringBuilder sb = new StringBuilder();
            sb.AppendLine(path + "  " + w + "x" + h);
            int cx = 0;
            while (cx < w)
            {
                if (colCount[cx] > 0) { cx++; continue; }
                int x0 = cx;
                while (cx < w && colCount[cx] == 0) cx++;
                if (cx - x0 >= 4) sb.AppendLine("  gap x=" + x0 + ".." + (cx - 1) + "  w=" + (cx - x0));
            }
            return sb.ToString();
        }
    }

    // -----------------------------------------------------------------------
    // Grid sheets: one image that carries every frame of every action.
    //
    // A single sheet is the only way to keep ONE character across a whole set
    // of frames: the model paints every panel in the same pass, so the face,
    // the thorn crown and the costume cannot drift from panel to panel the
    // way they do when every action is generated separately.
    //
    // The sheet is cut into a rows x cols grid. The model paints the grid
    // separators in a colour that keys out with the screen, so only JPEG
    // speckle survives in the gaps; a column or a row therefore belongs to a
    // figure when it carries a LONG unbroken run of foreground.
    // -----------------------------------------------------------------------

    // The longest unbroken run of foreground in every column (vertical=true)
    // or every row (vertical=false).
    static int[] MaxRuns(bool[] fg, int w, int h, bool vertical)
    {
        int n = vertical ? w : h;
        int m = vertical ? h : w;
        int[] runs = new int[n];
        for (int i = 0; i < n; i++)
        {
            int best = 0, cur = 0;
            for (int j = 0; j < m; j++)
            {
                bool on = vertical ? fg[i + j * w] : fg[j + i * w];
                if (!on) { cur = 0; continue; }
                cur++;
                if (cur > best) best = cur;
            }
            runs[i] = best;
        }
        return runs;
    }

    // Turns an occupancy profile into exactly n bands: the closest bands are
    // merged when there are too many, the widest band is split in half when
    // there are too few.
    static List<Band> BandsFromProfile(int[] runs, int n, int threshold)
    {
        List<Band> bands = new List<Band>();
        int i = 0;
        while (i < runs.Length)
        {
            if (runs[i] < threshold) { i++; continue; }
            int s = i;
            while (i < runs.Length && runs[i] >= threshold) i++;
            Band b = new Band(); b.x0 = s; b.x1 = i - 1;
            bands.Add(b);
        }

        while (bands.Count > n)
        {
            int bestGap = int.MaxValue, bestAt = -1;
            for (int k = 0; k < bands.Count - 1; k++)
            {
                int gap = bands[k + 1].x0 - bands[k].x1;
                if (gap < bestGap) { bestGap = gap; bestAt = k; }
            }
            if (bestAt < 0) break;
            Band merged = new Band();
            merged.x0 = bands[bestAt].x0;
            merged.x1 = bands[bestAt + 1].x1;
            bands[bestAt] = merged;
            bands.RemoveAt(bestAt + 1);
        }

        while (bands.Count < n)
        {
            int best = -1, bestW = -1;
            for (int k = 0; k < bands.Count; k++)
            {
                int bw = bands[k].x1 - bands[k].x0;
                if (bw > bestW) { bestW = bw; best = k; }
            }
            if (best < 0) break;
            int mid = (bands[best].x0 + bands[best].x1) / 2;
            Band a = new Band(); a.x0 = bands[best].x0; a.x1 = mid;
            Band b = new Band(); b.x0 = mid + 1; b.x1 = bands[best].x1;
            bands[best] = a;
            bands.Insert(best + 1, b);
        }
        return bands;
    }

    // Renders one cell of a grid sheet into a sprite frame.
    static int[] RenderCell(int[] px, int[] label, int sw, int sh, int compCount,
                            Box c, List<int> ids, double sc, int target, int outline,
                            bool alignToBaseline, StringBuilder info)
    {
        int bw = c.maxX - c.minX + 1, bh = c.maxY - c.minY + 1;
        if (bw < 1 || bh < 1) { info.Append("empty "); return new int[target * target * 4]; }
        double use = sc;
        double lim = target - 2 * outline;
        if (bw * use > lim) use = lim / bw;
        if (bh * use > lim) use = lim / bh;
        int dw = (int)Math.Round(bw * use), dh = (int)Math.Round(bh * use);
        if (dw < 1) dw = 1;
        if (dh < 1) dh = 1;
        int offX = (target - dw) / 2;
        int offY = alignToBaseline ? target - outline - dh : (target - dh) / 2;
        if (offY < 0) offY = 0;
        if (offY + dh > target) offY = target - dh;

        bool[] mine = new bool[compCount];
        foreach (int id in ids) if (id >= 0 && id < compCount) mine[id] = true;

        int[] f = new int[target * target * 4];
        for (int y = 0; y < dh; y++)
        {
            int sy0 = c.minY + (int)((long)y * bh / dh);
            int sy1 = c.minY + (int)((long)(y + 1) * bh / dh);
            if (sy1 <= sy0) sy1 = sy0 + 1;
            if (sy1 > c.maxY + 1) sy1 = c.maxY + 1;
            for (int x = 0; x < dw; x++)
            {
                int sx0 = c.minX + (int)((long)x * bw / dw);
                int sx1 = c.minX + (int)((long)(x + 1) * bw / dw);
                if (sx1 <= sx0) sx1 = sx0 + 1;
                if (sx1 > c.maxX + 1) sx1 = c.maxX + 1;

                int fg = 0, total = 0;
                long sr = 0, sg = 0, sb = 0;
                for (int sy = sy0; sy < sy1; sy++)
                {
                    for (int sx = sx0; sx < sx1; sx++)
                    {
                        total++;
                        if (sx < 0 || sy < 0 || sx >= sw || sy >= sh) continue;
                        int lab = label[sy * sw + sx];
                        if (lab < 0 || lab >= mine.Length || !mine[lab]) continue;
                        int so = (sx + sy * sw) * 4;
                        int r = px[so], g = px[so + 1], b = px[so + 2];
                        if (IsKey(r, g, b)) continue;
                        fg++;
                        sr += r; sg += g; sb += b;
                    }
                }
                if (fg == 0) continue;
                if (fg * 2 < total) continue;

                int pr2 = (int)(sr / fg), pg2 = (int)(sg / fg), pb2 = (int)(sb / fg);
                int dofs = (offX + x + (offY + y) * target) * 4;
                f[dofs] = pr2; f[dofs + 1] = pg2; f[dofs + 2] = pb2; f[dofs + 3] = 255;
                if (pb2 - pg2 > 6 && pr2 - pg2 > 6)
                {
                    if (pb2 > pg2) f[dofs + 2] = (byte)(pg2 + (int)((pb2 - pg2) * 0.30));
                    if (pr2 > pg2) f[dofs] = (byte)(pg2 + (int)((pr2 - pg2) * 0.30));
                }
            }
        }

        int bottom = -1, top = -1;
        for (int y = 0; y < target && top < 0; y++)
            for (int x = 0; x < target; x++)
                if (f[(x + y * target) * 4 + 3] != 0) { top = y; break; }
        for (int y = target - 1; y >= 0 && bottom < 0; y--)
            for (int x = 0; x < target; x++)
                if (f[(x + y * target) * 4 + 3] != 0) { bottom = y; break; }

        int wantBottom = target - 1 - outline;
        if (bottom >= 0 && bottom != wantBottom)
        {
            int delta = wantBottom - bottom;
            if (top + delta >= 0) ShiftDown(f, target, target, delta);
        }

        // The horizontal centring is done at the very end of the pipeline, on
        // the finished frame including its outline, so that the frame and the
        // acceptance check measure exactly the same pixels.


        info.Append(dw + "x" + dh + "@(" + offX + "," + offY + ") src=(" + c.minX + "," + c.minY + ")-(" + c.maxX + "," + c.maxY + ")");
        return f;
    }

    // Centres a finished frame on the canvas.
    //
    // A standing figure is centred on its body axis, the horizontal centre of
    // the lower band of the silhouette (legs and hem), because a book held out
    // to one side makes the bounding box lopsided. A figure that lies down has
    // no body axis in that sense, it is centred on the centre of its own
    // silhouette instead.
    //
    // This runs on the finished frame, outline included, so that the frame and
    // the acceptance check measure exactly the same pixels.
    static void CenterFrame(int[] px, int w, int h)
    {
        int minX = w, maxX = -1, minY = h, maxY = -1;
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                if (px[(x + y * w) * 4 + 3] == 0) continue;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
            }
        }
        if (maxX < 0) return;

        int bw = maxX - minX + 1, bh = maxY - minY + 1;
        int axis;
        if (bw > bh)
        {
            axis = (minX + maxX) / 2;
        }
        else
        {
            int band = Math.Max(2, bh / 8);
            long sum = 0;
            int count = 0;
            for (int y = maxY - band + 1; y <= maxY; y++)
            {
                if (y < 0) continue;
                for (int x = 0; x < w; x++)
                {
                    if (px[(x + y * w) * 4 + 3] == 0) continue;
                    sum += x;
                    count++;
                }
            }
            axis = count > 0 ? (int)(sum / count) : w / 2;
        }

        int dx = w / 2 - axis;
        if (dx == 0) return;
        if (dx + minX < 0 || dx + maxX >= w) return;
        ShiftX(px, w, h, dx);
    }

    // Finds the grid separators of a pose sheet and paints them out.
    //
    // The model paints the separators as long dark bars. A separator carries
    // no bright pixel at all, while a figure column or row always contains
    // hair, skin or cloth, which are bright. The bar also has to run through
    // the whole sheet, because a figure never touches the top and the bottom
    // edge at the same time.
    //
    // Returns the centre of every separator, in order.
    static List<int> FindSeparators(int[] px, int w, int h, bool vertical, bool[] fg)
    {
        int n = vertical ? w : h;
        int m = vertical ? h : w;
        List<int> hit = new List<int>();
        for (int i = 0; i < n; i++)
        {
            int dark = 0, bright = 0;
            int minI = -1, maxI = -1;
            for (int j = 0; j < m; j++)
            {
                int idx = vertical ? (i + j * w) : (j + i * w);
                if (!fg[idx]) continue;
                int o = idx * 4;
                int r = px[o], g = px[o + 1], b = px[o + 2];
                int mx = r > g ? r : g; if (b > mx) mx = b;
                if (mx > 130) { bright++; continue; }
                dark++;
                if (minI < 0) minI = j;
                maxI = j;
            }
            if (bright > 0) continue;
            if (dark < m * 3 / 10) continue;
            hit.Add(i);
            for (int j = 0; j < m; j++)
            {
                int idx = vertical ? (i + j * w) : (j + i * w);
                int o = idx * 4;
                px[o] = 0xFF; px[o + 1] = 0x00; px[o + 2] = 0xFF; px[o + 3] = 255;
                fg[idx] = false;
            }
        }
        List<int> groups = new List<int>();
        int k = 0;
        while (k < hit.Count)
        {
            int s = hit[k];
            int last = hit[k];
            k++;
            while (k < hit.Count && hit[k] == last + 1) { last = hit[k]; k++; }
            groups.Add((s + last) / 2);
        }
        return groups;
    }

    // Turns the separator positions into the bounds of every panel.
    static int[] PanelBounds(List<int> separators, int size, int count)
    {
        int[] bounds = new int[count + 1];
        if (separators.Count == count - 1)
        {
            bounds[0] = 0;
            for (int i = 0; i < separators.Count; i++) bounds[i + 1] = separators[i];
            bounds[count] = size;
        }
        else
        {
            for (int i = 0; i <= count; i++) bounds[i] = size * i / count;
        }
        return bounds;
    }

    // Labels the foreground of ONE panel only.
    //
    // The sheet is cut per panel before anything is measured, because a magic
    // effect that spills over the border of its panel would otherwise join
    // the figure above it into one blob and swallow the whole neighbour.
    static void ComponentsIn(bool[] fg, int[] label, int w, int x0, int y0, int x1, int y1,
                             List<Comp> all, ref int nextId)
    {
        int rw = x1 - x0 + 1, rh = y1 - y0 + 1;
        if (rw < 1 || rh < 1) return;
        bool[] sub = new bool[rw * rh];
        for (int y = 0; y < rh; y++)
            for (int x = 0; x < rw; x++)
                if (fg[(x0 + x) + (y0 + y) * w]) sub[x + y * rw] = true;

        int[] stack = new int[rw * rh];
        for (int s = 0; s < rw * rh; s++)
        {
            int gx = x0 + s % rw, gy = y0 + s / rw;
            if (!sub[s] || label[gx + gy * w] >= 0) continue;
            int sp = 0;
            stack[sp++] = s;
            label[gx + gy * w] = nextId;
            Box b = new Box();
            b.minX = rw; b.minY = rh; b.maxX = -1; b.maxY = -1; b.area = 0; b.cx = 0;
            while (sp > 0)
            {
                int i = stack[--sp];
                int x = i % rw, y = i / rw;
                b.area++;
                if (x < b.minX) b.minX = x;
                if (x > b.maxX) b.maxX = x;
                if (y < b.minY) b.minY = y;
                if (y > b.maxY) b.maxY = y;
                for (int dy = -1; dy <= 1; dy++)
                {
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        if (dx == 0 && dy == 0) continue;
                        int nx = x + dx, ny = y + dy;
                        if (nx < 0 || ny < 0 || nx >= rw || ny >= rh) continue;
                        int ni = nx + ny * rw;
                        if (!sub[ni]) continue;
                        int gi = (x0 + nx) + (y0 + ny) * w;
                        if (label[gi] >= 0) continue;
                        label[gi] = nextId;
                        stack[sp++] = ni;
                    }
                }
            }
            b.minX += x0; b.maxX += x0; b.minY += y0; b.maxY += y0;
            b.cx = (b.minX + b.maxX) / 2;
            Comp c = new Comp();
            c.box = b;
            c.id = nextId;
            all.Add(c);
            nextId++;
        }
    }

    // True when the component holds at least one bright pixel. Hair, skin and
    // cloth are bright; the dark frames the model draws around the panels and
    // the JPEG speckle of the grid separators are not, so those never become
    // part of a figure.
    static bool HasBright(int[] px, int[] label, int w, Box b, int id)
    {
        for (int y = b.minY; y <= b.maxY; y++)
            for (int x = b.minX; x <= b.maxX; x++)
            {
                if (label[x + y * w] != id) continue;
                int o = (x + y * w) * 4;
                int r = px[o], g = px[o + 1], bl = px[o + 2];
                int mx = r > g ? r : g; if (bl > mx) mx = bl;
                if (mx > 130) return true;
            }
        return false;
    }

    // Cuts one grid sheet into a whole animation set.
    //
    // names        the output file names, in row major order
    // standing     the cell indices that show a standing character; the scale
    //              of the whole set is derived from them, so every standing
    //              frame ends up exactly the same size and the frames that
    //              show the character lying down keep that scale
    public static string SliceGrid(string sheetPath, string[] names, int rows, int cols,
                                    int[] standing, string outDir, int target, int margin,
                                    int maxColors, double minAreaRatio,
                                    bool alignToBaseline, int outline)
    {
        if (names.Length != rows * cols) return "ERROR: names must be rows * cols";
        StringBuilder log = new StringBuilder();

        using (Bitmap src = new Bitmap(sheetPath))
        {
            int sw = src.Width, sh = src.Height;
            int[] px = ReadPixels(src);

            bool[] fg = new bool[sw * sh];
            for (int i = 0; i < sw * sh; i++)
            {
                int o = i * 4;
                fg[i] = !IsKey(px[o], px[o + 1], px[o + 2]);
            }

            List<int> colSeps = FindSeparators(px, sw, sh, true, fg);
            List<int> rowSeps = FindSeparators(px, sw, sh, false, fg);
            int[] colBounds = PanelBounds(colSeps, sw, cols);
            int[] rowBounds = PanelBounds(rowSeps, sh, rows);
            log.AppendLine("grid " + sw + "x" + sh + "  separators col=" + colSeps.Count + " row=" + rowSeps.Count);
            foreach (int s in colSeps) log.AppendLine("  col sep " + s);
            foreach (int s in rowSeps) log.AppendLine("  row sep " + s);

            int[] label = new int[sw * sh];
            for (int i = 0; i < sw * sh; i++) label[i] = -1;
            List<Comp> comps = new List<Comp>();
            int nextId = 0;

            List<Box> boxes = new List<Box>();
            List<List<int>> keepIds = new List<List<int>>();

            for (int r = 0; r < rows; r++)
            {
                for (int c = 0; c < cols; c++)
                {
                    int rx0 = colBounds[c], rx1 = colBounds[c + 1];
                    int ry0 = rowBounds[r], ry1 = rowBounds[r + 1];
                    if (rx1 > sw - 1) rx1 = sw - 1;
                    if (ry1 > sh - 1) ry1 = sh - 1;
                    if (rx0 > rx1) rx0 = rx1;
                    if (ry0 > ry1) ry0 = ry1;

                    List<int> ids = new List<int>();
                    ComponentsIn(fg, label, sw, rx0, ry0, rx1, ry1, comps, ref nextId);
                    foreach (Comp comp in comps)
                    {
                        Box b = comp.box;
                        int ccx = (b.minX + b.maxX) / 2;
                        int ccy = (b.minY + b.maxY) / 2;
                        if (ccx < rx0 || ccx > rx1 || ccy < ry0 || ccy > ry1) continue;
                        if (!HasBright(px, label, sw, b, comp.id)) continue;
                        ids.Add(comp.id);
                    }

                    int mainId = -1, biggest = 0;
                    foreach (int id in ids)
                    {
                        int a = comps[id].box.area;
                        if (a > biggest) { biggest = a; mainId = id; }
                    }
                    if (mainId < 0)
                    {
                        Box z = new Box(); z.minX = 0; z.minY = 0; z.maxX = -1; z.maxY = -1; z.area = 0; z.cx = 0;
                        boxes.Add(z); keepIds.Add(new List<int>());
                        continue;
                    }

                    int rw = rx1 - rx0 + 1, rh = ry1 - ry0 + 1;
                    bool[] sub = new bool[rw * rh];
                    for (int y = 0; y < rh; y++)
                        for (int x = 0; x < rw; x++)
                            if (label[(rx0 + x) + (ry0 + y) * sw] == mainId) sub[x + y * rw] = true;
                    int[] subDist = ChamferDist(sub, rw, rh);

                    int mainH = comps[mainId].box.maxY - comps[mainId].box.minY;
                    // How far a loose part may sit from the body before it is
                    // treated as belonging to the next panel instead.
                    int touchLimit = Math.Max(8, mainH / 20);

                    List<int> keep = new List<int>();
                    foreach (int id in ids)
                    {
                        if (id == mainId) { keep.Add(id); continue; }
                        Box cb = comps[id].box;
                        int stripW = cb.maxX - cb.minX + 1;
                        int stripH = cb.maxY - cb.minY + 1;
                        if (stripW <= 8 && stripH > rh * 3 / 4) continue;
                        if (cb.area >= biggest * minAreaRatio) { keep.Add(id); continue; }
                        int minDist = int.MaxValue;
                        for (int y = cb.minY; y <= cb.maxY; y++)
                            for (int x = cb.minX; x <= cb.maxX; x++)
                            {
                                int lx = x - rx0, ly = y - ry0;
                                if (lx < 0 || ly < 0 || lx >= rw || ly >= rh) continue;
                                if (label[x + y * sw] != id) continue;
                                int d = subDist[lx + ly * rw];
                                if (d < minDist) minDist = d;
                            }
                        if (minDist <= touchLimit) keep.Add(id);
                    }
                    if (keep.Count == 0) keep.Add(mainId);
                    keepIds.Add(keep);

                    if (log != null)
                    {
                        foreach (int id in keep)
                        {
                            Box kb = comps[id].box;
                            log.AppendLine("    " + names[r * cols + c] + " comp " + id +
                                " area=" + kb.area +
                                " box=(" + kb.minX + "," + kb.minY + ")-(" + kb.maxX + "," + kb.maxY + ")" +
                                (id == mainId ? "  MAIN" : ""));
                        }
                    }

                    Box bb = new Box();
                    bb.minX = sw; bb.minY = sh; bb.maxX = -1; bb.maxY = -1; bb.area = 0; bb.cx = 0;
                    foreach (int id in keep)
                    {
                        Box cb = comps[id].box;
                        bb.minX = Math.Min(bb.minX, cb.minX);
                        bb.minY = Math.Min(bb.minY, cb.minY);
                        bb.maxX = Math.Max(bb.maxX, cb.maxX);
                        bb.maxY = Math.Max(bb.maxY, cb.maxY);
                        bb.area += cb.area;
                    }
                    if (bb.maxX < 0) { bb.minX = 0; bb.minY = 0; bb.maxX = 0; bb.maxY = 0; }
                    bb.cx = (bb.minX + bb.maxX) / 2;
                    boxes.Add(bb);
                }
            }

            // ONE body size for the whole set.
            //
            // The model does not draw every cell at the same size, so the
            // frames cannot be scaled by a single factor taken from the sheet.
            // Every frame is scaled by its OWN body length instead, so that
            // the character ends up the same size in all 21 frames.
            //
            // The body length is the longer side of the silhouette. For a
            // standing frame that is the height, for a frame where she lies
            // down it is the length of her body, which is the same measure.
            // That is what makes the body identical in every frame: she only
            // looks smaller in the frames where she falls over, because the
            // sprite shows her from a different angle and not because she
            // shrank.
            int inner = target - 2 * outline;

            // the body height of the set, used to tell a frame where she lies
            // down from a standing frame that only looks wide because an arm
            // is stretched out
            List<int> standHeights = new List<int>();
            for (int i = 0; i < boxes.Count; i++)
            {
                int w = boxes[i].maxX - boxes[i].minX + 1;
                int h = boxes[i].maxY - boxes[i].minY + 1;
                if (h >= w && h > 1) standHeights.Add(h);
            }
            standHeights.Sort();
            int standH = standHeights.Count > 0 ? standHeights[standHeights.Count / 2] : 1;

            double[] scales = new double[boxes.Count];
            for (int i = 0; i < boxes.Count; i++)
            {
                int w = boxes[i].maxX - boxes[i].minX + 1;
                int h = boxes[i].maxY - boxes[i].minY + 1;
                // the body length is the longer side of the silhouette: the
                // height while she stands, the length of her body while she
                // lies down. A standing frame that is only wider than it is
                // tall because an arm is stretched out still uses its height.
                int body = (h >= w || w <= standH + standH / 8) ? h : w;
                if (body < 1) body = 1;
                scales[i] = (double)inner / body;
            }

            List<int[]> frames = new List<int[]>();
            for (int i = 0; i < boxes.Count; i++)
            {
                StringBuilder info = new StringBuilder();
                int[] f = RenderCell(px, label, sw, sh, comps.Count, boxes[i], keepIds[i], scales[i],
                                     target, outline, alignToBaseline, info);
                frames.Add(f);
                log.AppendLine(names[i] + "  " + info.ToString());
            }

            if (maxColors > 0)
            {
                int[] pal = BuildPalette(frames, maxColors - 1);
                foreach (int[] fr in frames) MapToPalette(fr, pal);
            }

            if (!Directory.Exists(outDir)) Directory.CreateDirectory(outDir);
            foreach (int[] fr in frames)
            {
                Despeckle(fr, target, target);
                AddOutline(fr, target, target, outline);
                CenterFrame(fr, target, target);
            }
            for (int i = 0; i < frames.Count; i++)
            {
                string path = Path.Combine(outDir, names[i] + ".png");
                using (Bitmap res = new Bitmap(target, target, PixelFormat.Format32bppArgb))
                {
                    WritePixels(res, frames[i], target, target);
                    res.Save(path, ImageFormat.Png);
                }
            }
        }
        return "OK -> " + outDir + "\n" + log.ToString();
    }
}
