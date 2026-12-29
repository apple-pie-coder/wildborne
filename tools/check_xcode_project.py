"""Reads an Xcode project the way Xcode does and says what is wrong with it: a value that is
missing, an entry that points nowhere, or a file that is not there. Used by xcode_project.sh,
because Xcode itself runs on Macs only.   python3 -I tools/check_xcode_project.py FOLDER"""
import pathlib
import plistlib
import re
import sys

folder = pathlib.Path(sys.argv[1])
file = next(folder.glob("*.xcodeproj")) / "project.pbxproj"
text = re.sub(r"/\*.*?\*/|(?m:^//.*$)", " ", file.read_text())
words = re.findall(r'"(?:[^"\\\\]|\\\\.)*"|[{}()=;,]|[^\s{}()=;,"]+', text)
at = 0


def take(wanted=None):
    global at
    word = words[at]
    at += 1
    if wanted and word != wanted:
        sys.exit(f"xcode: {file.name} is damaged: {wanted} expected after {' '.join(words[max(0, at - 6):at])}")
    return word


def value():
    word = take()
    if word == "{":
        found = {}
        while words[at] != "}":
            key = take().strip('"')
            take("=")
            found[key] = value()
            take(";")
        take("}")
        return found
    if word == "(":
        found = []
        while words[at] != ")":
            found.append(value())
            if words[at] != ")":
                take(",")
        take(")")
        return found
    if word in "=;,})":
        sys.exit(f"xcode: {file.name} is damaged: a value is missing after {' '.join(words[max(0, at - 6):at])}")
    return word.strip('"')


project = value()
objects = project["objects"]
problems = []


def look(key, where):
    """Goes through a group as Xcode shows it and returns nothing but complaints."""
    entry = objects.get(key)
    if entry is None:
        problems.append(f"nothing is called {key}")
        return
    if entry.get("sourceTree") == "BUILT_PRODUCTS_DIR" or entry.get("sourceTree") == "SDKROOT":
        return
    path = where / entry["path"] if "path" in entry else where
    if entry["isa"] == "PBXFileReference" and not path.exists():
        problems.append(f"{path.relative_to(folder)} is not there")
    for child in entry.get("children", []):
        look(child, path)


root = objects[project["rootObject"]]
look(root["mainGroup"], folder)
for key, entry in objects.items():
    for name in ("fileRef", "buildConfigurationList", "productReference"):
        if name in entry and entry[name] not in objects:
            problems.append(f"{name} of {key} points nowhere")
    for name in ("files", "buildPhases", "buildConfigurations", "targets"):
        problems += [f"{one} in {name} of {key} points nowhere" for one in entry.get(name, []) if one not in objects]
    settings = entry.get("buildSettings", {})
    for name in ("INFOPLIST_FILE", "CODE_SIGN_ENTITLEMENTS"):
        if name in settings and not (folder / settings[name]).exists():
            problems.append(f"{settings[name]} is not there")
for one in folder.rglob("*.plist"):
    plistlib.loads(one.read_bytes())
if problems:
    sys.exit("xcode: " + "; ".join(problems))
print(f"xcode: the project can be read, {len(objects)} entries, every file is there")
