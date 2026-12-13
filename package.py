"""Package a freshly built place and all source. Usage: python3 package.py <folder>."""
from hashlib import sha256
from pathlib import Path
import sys
from xml.etree import ElementTree
from zipfile import ZIP_DEFLATED, ZipFile


def package(out: Path) -> None:
    root = Path(__file__).resolve().parent
    place = (root / "RoyalUr.rbxlx").read_bytes()
    tree = ElementTree.fromstring(place)
    assert tree.tag == "roblox" and tree.get("version") == "4"
    objects = tree.findall(".//Item")
    references = {obj.attrib["referent"] for obj in objects}
    assert len(references) == len(objects)
    assert all(ref.text in references | {"null"} for ref in tree.iter("Ref"))
    sources = {}
    for obj in objects:
        props = obj.find("Properties")
        script = props.find("*[@name='Source']")
        if script is not None:
            name = props.findtext("*[@name='Name']")
            sources[f"src/{name}.luau"] = script.text.encode()
    assert set(sources) == {p.relative_to(root).as_posix() for p in (root / "src").glob("*.luau")}
    assert all((root / name).read_bytes() == code for name, code in sources.items())
    include = [".gitignore", "README.md", "studio.md", "package.py", "build.luau", "scenery.luau"]
    include += sorted(sources) + ["test/logic.luau", "test/flow.luau"]
    out.mkdir(parents=True, exist_ok=True)
    with ZipFile(out / "source.zip", "w", ZIP_DEFLATED) as z:
        for name in include:
            z.write(root / name, name)
    (out / "studio.md").write_bytes((root / "studio.md").read_bytes())
    (out / "RoyalUr.rbxlx").write_bytes(place)
    with ZipFile(out / "source.zip") as z:
        assert z.testzip() is None and z.namelist() == include
        for name in include:
            assert z.read(name) == (root / name).read_bytes()
    for name in ["RoyalUr.rbxlx", "source.zip", "studio.md"]:
        data = (out / name).read_bytes()
        print(name, len(data), sha256(data).hexdigest())


if __name__ == "__main__":
    package(Path(sys.argv[1]))
