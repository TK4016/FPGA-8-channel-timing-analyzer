from pathlib import Path
from pptx import Presentation

p = Path(r"D:\Documents\FPGA02workspace\output\8通道数字时序分析装置-决赛答辩-去AI味版-最终.pptx")
prs = Presentation(p)
for i, slide in enumerate(prs.slides, 1):
    print(f"\n=== Slide {i} ===")
    for shape in slide.shapes:
        if shape.has_text_frame:
            t = shape.text_frame.text.strip()
            if t:
                print(t.replace("\n", " | "))
        if shape.has_table:
            for row in shape.table.rows:
                print(" || ".join(c.text.strip().replace("\n", " ") for c in row.cells))
    if slide.has_notes_slide:
        notes = slide.notes_slide.notes_text_frame.text.strip()
        if notes:
            print("[NOTES]", notes.replace("\n", " | "))
