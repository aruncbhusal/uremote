import os
import sys

def audit_folder(root_folder):
    """
    Walks through the specified directory and prints the content 
    of every CSV file found for easy copy-pasting.
    """
    if not os.path.isdir(root_folder):
        print(f"Error: '{root_folder}' is not a valid directory.")
        return

    print(f"## AUDIT DUMP FOR: {os.path.abspath(root_folder)}")
    print(f"## STATUS: 2026 PURGE MODE\n")

    for root, _, files in os.walk(root_folder):
        for file in files:
            if file.endswith('.csv'):
                file_path = os.path.join(root, file)
                
                print(f"FILE: {file_path}")
                print("--- CONTENT START ---")
                
                try:
                    with open(file_path, mode='r', encoding='utf-8', errors='ignore') as f:
                        lines = f.readlines()
                        if not lines:
                            print("[EMPTY]")
                        else:
                            for line in lines:
                                if line.strip():
                                    print(line.strip())
                except Exception as e:
                    print(f"[FAILED TO READ: {e}]")
                
                print("--- CONTENT END ---\n")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python audit_script.py <folder_name>")
        print("Example: python audit_script.py LG/")
    else:
        audit_folder(sys.argv[1])