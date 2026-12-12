// Puts Frontline's icon and version details into Godot's Windows export
// template, before the export embeds the game in it.
//
//   node brand_windows_template.mjs <template.exe> <icon.ico> <version>
//
// Why the template and not the export: Godot's window code loads its icon from
// the exe by the name GODOT_ICON as the window opens. The export's own
// resource patching (application/modify_resources) writes the new icon under
// another name, so that lookup fails and the first seconds show Windows' blank
// icon (4.7.2), and with patching off they show Godot's. Patching the finished
// exe isn't safe either: the game's data is appended to it. So the release
// workflow rewrites the template in place, keeping the name GODOT_ICON, and the
// preset leaves modify_resources off.
//
// Needs the resedit package (npm), installed beside a copy of this script.

import { readFileSync, writeFileSync } from "node:fs";
import * as PE from "pe-library";
import * as ResEdit from "resedit";

const [templatePath, iconPath, version] = process.argv.slice(2);
if (!templatePath || !iconPath || !version) {
	console.error("usage: node brand_windows_template.mjs <template.exe> <icon.ico> <version>");
	process.exit(2);
}

// Godot 4.8's templates keep a COFF symbol table after their sections, and a
// .gnu_debuglink section (named through that table's strings) after .reloc.
// pe-library refuses both ("Binary with symbols is not supported", "After
// Resource section, sections except for relocation are not supported").
// Windows reads neither: the debugger's link and the table are cut off, and
// the header no longer counts them.
function withoutSymbols(buf) {
	const pe = buf.readUInt32LE(0x3c);
	const symbols = buf.readUInt32LE(pe + 12);
	if (symbols === 0) return buf;
	let sections = buf.readUInt16LE(pe + 6);
	const opt = pe + 24;
	const table = opt + buf.readUInt16LE(pe + 20);
	let end = symbols;
	// the trailing sections named "/n" (an offset into the dropped strings)
	while (sections > 0 && buf[table + 40 * (sections - 1)] === 0x2f) {
		const s = table + 40 * (sections - 1);
		buf.writeUInt32LE(buf.readUInt32LE(s + 12), opt + 56); // SizeOfImage: up to where it began
		if (buf.readUInt32LE(s + 16) > 0) end = Math.min(end, buf.readUInt32LE(s + 20));
		buf.fill(0, s, s + 40);
		sections--;
	}
	buf.writeUInt16LE(sections, pe + 6);
	buf.writeUInt32LE(0, pe + 12);
	buf.writeUInt32LE(0, pe + 16);
	return buf.subarray(0, end);
}

// Windows wants four numbers; "1.42.0-pr.7" becomes 1.42.0.0
const nums = version.split("-")[0].split(".").map((n) => parseInt(n, 10) || 0);
while (nums.length < 4) nums.push(0);
const version4 = nums.slice(0, 4).join(".");

const exe = PE.NtExecutable.from(withoutSymbols(readFileSync(templatePath)), { ignoreCert: true });
const res = PE.NtExecutableResource.from(exe);

const RT_GROUP_ICON = 14;
const group = res.entries.find((e) => e.type === RT_GROUP_ICON && e.id === "GODOT_ICON");
if (!group) {
	console.error("no GODOT_ICON icon group in the template: Godot changed how it names its icon");
	process.exit(1);
}
const icon = ResEdit.Data.IconFile.from(readFileSync(iconPath));
ResEdit.Resource.IconGroupEntry.replaceIconsForResource(
	res.entries,
	"GODOT_ICON",
	group.lang,
	icon.icons.map((i) => i.data),
);

const infos = ResEdit.Resource.VersionInfo.fromEntries(res.entries);
const info = infos.length > 0 ? infos[0] : ResEdit.Resource.VersionInfo.createEmpty();
info.setFileVersion(version4);
info.setProductVersion(version4);
const langs = info.getAllLanguagesForStringValues();
const lang = langs.length > 0 ? langs[0] : { lang: 1033, codepage: 1200 };
info.setStringValues(lang, {
	CompanyName: "Frontline",
	FileDescription: "Frontline",
	FileVersion: version4,
	InternalName: "Frontline",
	LegalCopyright: "",
	OriginalFilename: "Frontline.exe",
	ProductName: "Frontline",
	ProductVersion: version,
});
info.outputToResourceEntries(res.entries);

res.outputResource(exe);
writeFileSync(templatePath, Buffer.from(exe.generate()));
console.log(`branded ${templatePath}: GODOT_ICON (${icon.icons.length} sizes), version ${version4}`);
