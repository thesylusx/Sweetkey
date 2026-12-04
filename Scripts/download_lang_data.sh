#!/bin/sh
# বাংলা ভাষার ডেটা নামায় (xcodegen generate-এর আগে project.yml-এর preGenCommand থেকে চলে)।
# উৎস: github.com/wasi-master/wmkeyboard-data (নির্দিষ্ট commit পিন করা, যাতে পরে উৎস বদলালেও ফল একই থাকে)।
# ফাইলগুলো Shared/ ফোল্ডারে বসে, তাই অ্যাপ ও কিবোর্ড এক্সটেনশনের bundle-এ যায় (bangla_words.txt-এর মতো)।
# ব্যর্থ হলেও বিল্ড থামে না (exit 0); কিবোর্ড ফাইল না পেলে সেই সুবিধা বন্ধ রাখবে।
# লগে প্রতিটি ফাইলের সাইজ, লাইন সংখ্যা ও প্রথম ৩ লাইন ছাপা হয় (ফরম্যাট দেখার জন্য)।

BASE="https://raw.githubusercontent.com/wasi-master/wmkeyboard-data/801f31a4e314999b586ca6f5162396f65de17bc0/data/bn"
OUT="Shared"
TMP="$(mktemp -d)"
mkdir -p "$OUT"

# fetch_trim <দূরবর্তী নাম> <আউটপুট ফাইল> <সর্বোচ্চ লাইন; 0 মানে সব>
fetch_trim() {
    name="$1"
    target="$2"
    max="$3"

    if [ -s "$OUT/$target" ]; then
        echo "[lang-data] $target আগে থেকেই আছে, নামানো বাদ"
        return 0
    fi

    echo "[lang-data] নামানো হচ্ছে: $name"
    if curl -fsSL --retry 3 --connect-timeout 20 -o "$TMP/$name" "$BASE/$name"; then
        if [ "$max" = "0" ]; then
            gunzip -c "$TMP/$name" > "$OUT/$target"
        else
            gunzip -c "$TMP/$name" | head -n "$max" > "$OUT/$target"
        fi
    else
        echo "[lang-data] ⚠️ $name নামানো যায়নি (ইন্টারনেট/লিংক সমস্যা) — এই ফাইল ছাড়াই বিল্ড চলবে"
    fi

    if [ -s "$OUT/$target" ]; then
        echo "[lang-data] ✅ $target: $(du -h "$OUT/$target" | cut -f1), $(wc -l < "$OUT/$target") লাইন"
        echo "[lang-data] $target-এর প্রথম ৩ লাইন:"
        head -n 3 "$OUT/$target"
    else
        rm -f "$OUT/$target"
        echo "[lang-data] ⚠️ $target তৈরি হয়নি"
    fi
}

# শব্দ + সত্যিকারের গণনা (বেশি চলতি আগে): "শব্দ গণনা"
fetch_trim "bn_full_v2.txt.gz" "bn_freq.txt" 150000

# পরবর্তী শব্দের জোড়া: "শব্দ১ শব্দ২ গণনা" ও "শব্দ১ শব্দ২ শব্দ৩ গণনা" (গণনার বড় থেকে ছোট ক্রমে)
fetch_trim "bn_bigrams.txt.gz" "bn_bigrams.txt" 80000
fetch_trim "bn_trigrams.txt.gz" "bn_trigrams.txt" 40000

# ইমোজি (JSON, সবটা) ও ইংরেজি হরফে লেখা বাংলার বিভিন্ন বানান (পরে ব্যবহারের জন্য; ফরম্যাট লগ দেখে দেখা হবে)
fetch_trim "bn_emoji.json.gz" "bn_emoji.json" 0
fetch_trim "bn_rom_v2.txt.gz" "bn_rom.txt" 150000

rm -rf "$TMP"
echo "[lang-data] শেষ"
exit 0
