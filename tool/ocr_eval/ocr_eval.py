#!/usr/bin/env python3
"""OCR evaluation harness for Arabic/English invoices (spec section 11, phase 7).

Engine-agnostic: it only needs, per image, the text an engine produced and the
ground truth. Today it drives the `tesseract` CLI; to evaluate another engine,
dump its text to <image>.txt next to the image and use --from-txt.

Ground truth (truth.json):
  [{"image": "a.png", "text": "full reference text",
    "fields": {"amount": "1,250.50", "date": "2026-12-05", "invoice_no": "INV-1042"}}]

Metrics
  CER            character error rate on normalized text (Levenshtein / len(ref))
  field recall   amount, date, invoice_no found in the OCR text after normalizing
                 Arabic-Indic / Persian digits and separators. A field counts only
                 if the *exact value* is recoverable (a wrong digit is a miss).
  time           ms per image

Modes
  --gen DIR [--n N --seed S]   write SYNTHETIC invoices + truth.json (smoke test only!)
  --run DIR [--lang ara+eng --psm 6 --from-txt]   score a folder, print report
Synthetic renders prove the harness works. They are NOT evidence of accuracy on
real invoices - use photos of real, de-identified invoices for the decision.
"""
import argparse, json, math, os, random, re, subprocess, sys, time

AR_DIGITS = {**{ord(c): str(i) for i, c in enumerate("٠١٢٣٤٥٦٧٨٩")},
             **{ord(c): str(i) for i, c in enumerate("۰۱۲۳۴۵۶۷۸۹")},
             ord("٫"): ".", ord("٬"): ","}


def norm(s: str) -> str:
    s = s.translate(AR_DIGITS)
    s = re.sub(r"[\u064B-\u065F\u0640\u200e\u200f\u202a-\u202e]", "", s)  # marks, tatweel, bidi
    s = re.sub(r"[أإآٱ]", "ا", s).replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"\s+", " ", s).strip().lower()


def lev(a: str, b: str) -> int:
    if not a: return len(b)
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb)))
        prev = cur
    return prev[-1]


def cer(ref: str, hyp: str) -> float:
    r, h = norm(ref), norm(hyp)
    return lev(r, h) / max(1, len(r))


def _num(tok: str):
    t = tok.strip(".,")
    if not t: return None
    if "," in t and "." in t:
        t = t.replace(",", "") if t.rfind(".") > t.rfind(",") else t.replace(".", "").replace(",", ".")
    elif "," in t:
        t = t.replace(",", "") if re.fullmatch(r"\d{1,3}(,\d{3})+", t) else t.replace(",", ".")
    try: return float(t)
    except ValueError: return None


def has_amount(text: str, truth: str) -> bool:
    want = _num(norm(truth))
    return want is not None and any(
        v is not None and abs(v - want) < 0.005
        for v in (_num(m) for m in re.findall(r"\d[\d.,]*", norm(text))))


def has_date(text: str, truth: str) -> bool:
    y, m, d = map(int, norm(truth).split("-"))
    t = norm(text)
    for a, b, c in re.findall(r"(\d{1,4})[-/.](\d{1,2})[-/.](\d{1,4})", t):
        a, b, c = int(a), int(b), int(c)
        if (a, b, c) == (y, m, d) or (c, b, a) == (y, m, d) or (c, a, b) == (y, m, d):
            return True
    return False


def has_ref(text: str, truth: str) -> bool:
    squash = lambda s: re.sub(r"[\s\-_:#]", "", norm(s))
    return squash(truth) in squash(text)


CHECK = {"amount": has_amount, "date": has_date, "invoice_no": has_ref}


def run_tesseract(img, lang, psm):
    t0 = time.time()
    out = subprocess.run(["tesseract", img, "-", "-l", lang, "--psm", str(psm)],
                         capture_output=True, text=True, timeout=120)
    return out.stdout, (time.time() - t0) * 1000


def evaluate(folder, lang, psm, from_txt):
    truth = json.load(open(os.path.join(folder, "truth.json"), encoding="utf-8"))
    rows, miss = [], []
    for item in truth:
        img = os.path.join(folder, item["image"])
        if from_txt:
            text, ms = open(img + ".txt", encoding="utf-8").read(), 0.0
        else:
            text, ms = run_tesseract(img, lang, psm)
        row = {"image": item["image"], "tag": item.get("tag", ""), "cer": cer(item["text"], text), "ms": ms}
        for f, v in item.get("fields", {}).items():
            ok = CHECK[f](text, v)
            row[f] = ok
            if not ok: miss.append((item["image"], f, v))
        rows.append(row)
    return rows, miss


def report(rows, miss, meta):
    def agg(rs):
        o = {"n": len(rs), "cer": sum(r["cer"] for r in rs) / len(rs), "ms": sum(r["ms"] for r in rs) / len(rs)}
        for f in CHECK:
            xs = [r[f] for r in rs if f in r]
            o[f] = (sum(xs) / len(xs), len(xs)) if xs else None
        return o
    tags = sorted({r["tag"] for r in rows})
    lines = [f"# OCR evaluation", "", f"- engine: {meta}", f"- images: {len(rows)}", ""]
    lines += ["| subset | n | CER | amount | date | invoice no. | ms/img |", "|---|---:|---:|---:|---:|---:|---:|"]
    f = lambda v: "-" if v is None else f"{v[0]*100:.0f}% ({v[1]})"
    for name, rs in [("ALL", rows)] + [(t or "-", [r for r in rows if r["tag"] == t]) for t in tags]:
        a = agg(rs)
        lines.append(f"| {name} | {a['n']} | {a['cer']*100:.1f}% | {f(a['amount'])} | {f(a['date'])} | {f(a['invoice_no'])} | {a['ms']:.0f} |")
    if miss:
        lines += ["", "## Missed fields (first 25)"] + [f"- {i}: {fld} = {v}" for i, fld, v in miss[:25]]
    return "\n".join(lines)


# ----------------------------------------------------------------- synthetic
def gen(folder, n, seed):
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
    rnd = random.Random(seed)
    os.makedirs(folder, exist_ok=True)
    fp = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
    vendors = ["مؤسسة النور للتجارة", "شركة الأفق للمقاولات", "مطعم السلام", "Al Noor Trading", "صيدلية الشفاء"]
    items = ["أدوات مكتبية", "إيجار المحل", "فاتورة كهرباء", "خدمات صيانة", "Office supplies"]
    to_ar = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")
    truth = []
    for k in range(n):
        digits_ar = k % 2 == 1
        degraded = (k // 2) % 2 == 1
        amount = round(rnd.uniform(50, 99999), 2)
        a_txt = f"{amount:,.2f}"
        date = f"2026-{rnd.randint(1,12):02d}-{rnd.randint(1,28):02d}"
        inv = f"INV-{rnd.randint(1000,9999)}"
        vend = rnd.choice(vendors)
        item = rnd.choice(items)
        conv = (lambda s: s.translate(to_ar)) if digits_ar else (lambda s: s)
        lines = [vend, f"فاتورة رقم: {conv(inv[4:])}  ({inv})", f"التاريخ: {conv(date)}", f"البيان: {item}",
                 f"الإجمالي: {conv(a_txt)} ر.س"]
        W, H = 900, 420
        img = Image.new("L", (W, H), 255)
        d = ImageDraw.Draw(img)
        y = 30
        for i, t in enumerate(lines):
            font = ImageFont.truetype(fp, 40 if i == 0 else 32)
            d.text((W - 40, y), t, font=font, fill=0, anchor="ra", direction="rtl" if re.search("[\u0600-\u06FF]", t) else "ltr")
            y += 70
        if degraded:
            img = img.rotate(rnd.uniform(-2.5, 2.5), fillcolor=255, expand=False).filter(ImageFilter.GaussianBlur(1.1))
            px = img.load()
            for _ in range(int(W * H * 0.02)):
                px[rnd.randrange(W), rnd.randrange(H)] = rnd.choice((0, 255))
        name = f"syn_{k:03d}.png"
        img.save(os.path.join(folder, name))
        truth.append({"image": name, "tag": ("noisy" if degraded else "clean") + ("/ar-digits" if digits_ar else "/latin-digits"),
                      "text": "\n".join(lines),
                      "fields": {"amount": a_txt, "date": date, "invoice_no": inv}})
    json.dump(truth, open(os.path.join(folder, "truth.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"wrote {n} SYNTHETIC images + truth.json to {folder}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--gen"); ap.add_argument("--run")
    ap.add_argument("--n", type=int, default=40); ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--lang", default="ara+eng"); ap.add_argument("--psm", type=int, default=6)
    ap.add_argument("--from-txt", action="store_true"); ap.add_argument("--out")
    a = ap.parse_args()
    if a.gen: gen(a.gen, a.n, a.seed)
    elif a.run:
        rows, miss = evaluate(a.run, a.lang, a.psm, a.from_txt)
        ver = subprocess.run(["tesseract", "--version"], capture_output=True, text=True).stdout.splitlines()[0] if not a.from_txt else "external text"
        rep = report(rows, miss, f"{ver}, lang={a.lang}, psm={a.psm}")
        print(rep)
        if a.out: open(a.out, "w", encoding="utf-8").write(rep + "\n")
    else: ap.print_help(); sys.exit(1)
