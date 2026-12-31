import os
import re
import shutil

src_code = r"c:\Riza\Riset\Mandiri\BOTJAH\code"
dest_dir = r"c:\Riza\Riset\Mandiri\BOTJAH\BOTJAH_Firmware"

if not os.path.exists(dest_dir):
    os.makedirs(dest_dir)

processed_files = 0

for root, _, files in os.walk(src_code):
    # Skip hidden folders like .pio
    if ".pio" in root:
        continue
        
    for file in files:
        if file.endswith(".cpp") or file.endswith(".h") or file.endswith(".ino"):
            filepath = os.path.join(root, file)
            with open(filepath, "r", encoding="utf-8") as f:
                content = f.read()
            
            # Replace #include "path/to/file.h" with #include "file.h"
            content = re.sub(r'#include\s+"(?:.*?/)?([^/]+\.h)"', r'#include "\1"', content)
            
            dest_name = file
            if file == "main.cpp":
                dest_name = "BOTJAH_Firmware.ino"
            
            dest_path = os.path.join(dest_dir, dest_name)
            with open(dest_path, "w", encoding="utf-8") as f:
                f.write(content)
            processed_files += 1

print(f"Migration complete! {processed_files} files moved to {dest_dir}")
