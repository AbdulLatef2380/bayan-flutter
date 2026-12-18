# OCR evaluation harness
```bash
python3 tool/ocr_eval/ocr_eval.py --gen /tmp/syn --n 40            # SYNTHETIC smoke set (needs Pillow+raqm)
python3 tool/ocr_eval/ocr_eval.py --run /tmp/syn --lang ara+eng --psm 6 --out report.md
python3 tool/ocr_eval/ocr_eval.py --run real_set --from-txt         # another engine: write <image>.txt next to each image
```
`truth.json` format and metrics: see the docstring in `ocr_eval.py`. Use real, de-identified invoice photos for any adoption decision.
