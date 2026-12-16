#!/usr/bin/env python3
"""Writes the configurable-field settings into resources/ (settings.xml, properties.xml, strings.xml).

Field type ids must match source/FieldData.mc. Re-run after changing a list here:
    python3 tools/make_settings.py
"""
import os, re

ROOT = os.path.join(os.path.dirname(__file__), "..", "resources")

TYPES = [  # (id, label) in the order shown on the phone
    (0, "Off (empty)"), (1, "Heart rate"), (2, "Steps"), (3, "Distance today"), (4, "Calories"),
    (5, "Floors climbed"), (6, "Intensity minutes (week)"), (26, "Active minutes today"), (7, "Body Battery"),
    (8, "Stress"), (9, "Pulse Ox"), (10, "Respiration rate"), (11, "Recovery time"), (12, "Barometer + trend"),
    (13, "Altitude"), (25, "Watch temperature"), (14, "Watch battery %"), (15, "Battery days left"),
    (16, "Notifications"), (17, "Phone connection"), (18, "Alarms set"), (19, "Weather: high / low"),
    (20, "Weather: feels like"), (21, "Weather: wind"), (22, "Weather: humidity"), (23, "Weather: chance of rain"),
    (27, "Weather: UV index"), (24, "Next sunrise / sunset"),
]
SLOTS = [  # (slot, setting title, default type, shown in settings)
    (0, "Field 1: right, top", 1, True), (1, "Field 2: right, bottom", 2, True),
    (2, "(retired) right, third row", 12, False),
    (3, "Field 3: left, under the weather", 21, True), (4, "(retired) left, third row", 21, False),
    (5, "Field 4: upper left (with arc gauge)", 7, True), (6, "Field 5: upper right (with arc gauge)", 14, True),
    (7, "Top box (under the date)", -1, True),
]
TOP_EXTRA = [(-1, "Digital time")]  # slot 7 only: the box can show the time, any field, or nothing (Off)
SIZES = [(0, "Small"), (1, "Medium"), (2, "Large")]
COLORS = [(-1, "Auto (theme, alerts in colour)"), (0xFFFFFF, "White"), (0xAAAAAA, "Silver"), (0xFF5555, "Red"),
          (0xFFAA00, "Orange"), (0xFFFF55, "Yellow"), (0x55FF55, "Green"), (0x55FFAA, "Mint"),
          (0x55FFFF, "Cyan"), (0x00AAFF, "Blue"), (0xAA55FF, "Purple"), (0xFF55AA, "Pink")]

BEGIN, END = "<!-- FIELDS BEGIN (tools/make_settings.py) -->", "<!-- FIELDS END -->"

def replace_block(path, block, closing_tag):
    s = open(path).read()
    s = re.sub(re.escape(BEGIN) + ".*?" + re.escape(END) + "\n?", "", s, flags=re.S)
    s = s.replace(closing_tag, BEGIN + "\n" + block + END + "\n" + closing_tag, 1)
    open(path, "w").write(s)

strings, settings, props = [], [], []
for i, label in TYPES:
    strings.append(f'    <string id="FT{i}">{label}</string>')
strings.append('    <string id="FTm1">Digital time</string>')
for i, label in SIZES:
    strings.append(f'    <string id="FS{i}">{label}</string>')
for k, (v, label) in enumerate(COLORS):
    strings.append(f'    <string id="FC{k}">{label}</string>')
strings.append('    <string id="FBold">bold</string>')
for slot, title, default, shown in SLOTS:
    strings.append(f'    <string id="F{slot}Title">{title}</string>')
    strings.append(f'    <string id="F{slot}SizeTitle">{title.split(":")[0]}: size</string>')
    strings.append(f'    <string id="F{slot}BoldTitle">{title.split(":")[0]}: bold</string>')
    strings.append(f'    <string id="F{slot}ColorTitle">{title.split(":")[0]}: colour</string>')
    props += [f'    <property id="F{slot}Type" type="number">{default}</property>',
              f'    <property id="F{slot}Size" type="number">1</property>',
              f'    <property id="F{slot}Bold" type="boolean">false</property>',
              f'    <property id="F{slot}Color" type="number">-1</property>']
    if not shown:
        continue
    types = (TOP_EXTRA + TYPES) if slot == 7 else TYPES
    ent = "".join(f'<listEntry value="{i}">@Strings.FT{"m1" if i < 0 else i}</listEntry>' for i, _ in types)
    settings.append(f'    <setting propertyKey="@Properties.F{slot}Type" title="@Strings.F{slot}Title"><settingConfig type="list">{ent}</settingConfig></setting>')
    ent = "".join(f'<listEntry value="{i}">@Strings.FS{i}</listEntry>' for i, _ in SIZES)
    settings.append(f'    <setting propertyKey="@Properties.F{slot}Size" title="@Strings.F{slot}SizeTitle"><settingConfig type="list">{ent}</settingConfig></setting>')
    settings.append(f'    <setting propertyKey="@Properties.F{slot}Bold" title="@Strings.F{slot}BoldTitle"><settingConfig type="boolean"/></setting>')
    ent = "".join(f'<listEntry value="{v}">@Strings.FC{k}</listEntry>' for k, (v, _) in enumerate(COLORS))
    settings.append(f'    <setting propertyKey="@Properties.F{slot}Color" title="@Strings.F{slot}ColorTitle"><settingConfig type="list">{ent}</settingConfig></setting>')

replace_block(os.path.join(ROOT, "strings/strings.xml"), "\n".join(strings) + "\n", "</resources>")
replace_block(os.path.join(ROOT, "properties/properties.xml"), "\n".join(props) + "\n", "</properties>")
replace_block(os.path.join(ROOT, "settings/settings.xml"), "\n".join(settings) + "\n", "</settings>")
print("fields:", len(SLOTS), "types:", len(TYPES))
