from pathlib import Path
import struct


APPINFO_MAGIC_V41 = 0x07564429
APPINFO_MAGIC_V42 = 0x0756442A

def get_appinfo_shard(appid):
    h = int(appid) & 0xFFFFFFFF
    h ^= h >> 16
    h = (h * 0x85EBCA6B) & 0xFFFFFFFF
    h ^= h >> 13
    h = (h * 0xC2B2AE35) & 0xFFFFFFFF
    h ^= h >> 16

    return h & 0xFF

def read_v42_header(data):
    (
        magic,
        universe,
        shard_index,
        shard_count,
        app_count,
        index_size,
        string_count,
        string_table_size,
        data_size,
        index_crc,
        header_crc
    ) = struct.unpack_from("<11I", data, 0)

    if magic != APPINFO_MAGIC_V42:
        raise RuntimeError(
            f"Unsupported shard format: {hex(magic)}"
        )

    return {
        "shard_index": shard_index,
        "shard_count": shard_count,
        "app_count": app_count,
        "index_size": index_size,
        "string_count": string_count,
        "string_table_size": string_table_size,
        "data_size": data_size,
        "index_offset": 44,
        "string_table_offset": 44 + index_size,
        "data_offset": 44 + index_size + string_table_size
    }

def read_v42_index(data, header):
    entries = {}

    position = header["index_offset"]
    data_position = header["data_offset"]

    for _ in range(header["app_count"]):
        appid, flags, segment_size, remainder_size = (
            struct.unpack_from("<4I", data, position)
        )

        entries[appid] = {
            "offset": data_position + 20,
            "size": segment_size - 20
        }

        position += 16 + remainder_size
        data_position += segment_size

    return entries

def read_string_table(data, offset, string_count=None):
    if string_count is None:
        string_count = struct.unpack_from("<I", data, offset)[0]
        position = offset + 4
    else:
        position = offset

    strings = []

    for _ in range(string_count):
        end = data.index(b"\x00", position)

        value = data[position:end].decode(
            "utf-8",
            errors="replace"
        )

        strings.append(value)
        position = end + 1

    return strings


def read_cstring(data, position):
    end = data.index(b"\x00", position)

    value = data[position:end].decode(
        "utf-8",
        errors="replace"
    )

    return value, end + 1


def parse_object(data, position, strings):
    result = {}

    while True:
        value_type = data[position]
        position += 1

        if value_type == 0x08:
            return result, position

        key_index = struct.unpack_from("<I", data, position)[0]
        position += 4

        key = strings[key_index]

        if value_type == 0x00:
            value, position = parse_object(
                data,
                position,
                strings
            )

        elif value_type == 0x01:
            value, position = read_cstring(
                data,
                position
            )

        elif value_type == 0x02:
            value = struct.unpack_from(
                "<I",
                data,
                position
            )[0]
            position += 4

        elif value_type == 0x03:
            value = struct.unpack_from(
                "<f",
                data,
                position
            )[0]
            position += 4

        elif value_type == 0x04:
            value = struct.unpack_from(
                "<I",
                data,
                position
            )[0]
            position += 4

        elif value_type == 0x05:
            end = data.index(b"\x00\x00", position)

            if (end - position) % 2 != 0:
                end += 1

            value = data[position:end].decode(
                "utf-16-le",
                errors="replace"
            )
            position = end + 2

        elif value_type == 0x06:
            value = data[position:position + 4]
            position += 4

        elif value_type == 0x07:
            value = struct.unpack_from(
                "<Q",
                data,
                position
            )[0]
            position += 8

        elif value_type == 0x0A:
            value = struct.unpack_from(
                "<q",
                data,
                position
            )[0]
            position += 8

        else:
            raise RuntimeError(
                f"Unknown KeyValues type {hex(value_type)} "
                f"at byte {position - 5}"
            )

        result[key] = value


class AppInfoParser:
    def __init__(self, appinfo_file):
        self.appinfo_file = Path(appinfo_file)
        self.shard_directory = self.appinfo_file.parent / "appinfo"
        self.shard_cache = {}

        if self.shard_directory.is_dir() and any(
            self.shard_directory.glob("appinfo_*.vdf")
        ):
            self.version = 42
            return

        self.version = 41

        with self.appinfo_file.open("rb") as file:
            self.data = file.read()

        magic = struct.unpack_from("<I", self.data, 0)[0]

        if magic != APPINFO_MAGIC_V41:
            raise RuntimeError(
                f"Unsupported appinfo.vdf format: {hex(magic)}"
            )

        self.string_table_offset = struct.unpack_from(
            "<Q",
            self.data,
            8
        )[0]

        self.strings = read_string_table(
            self.data,
            self.string_table_offset
        )

    def load_v42_shard(self, shard_file):
        data = Path(shard_file).read_bytes()

        header = read_v42_header(data)
        entries = read_v42_index(data, header)

        strings = read_string_table(
            data,
            header["string_table_offset"],
            header["string_count"]
        )

        return {
            "data": data,
            "entries": entries,
            "strings": strings
        }

    def get_app(self, target_appid):
        if self.version == 42:
            shard_id = get_appinfo_shard(target_appid)

            if shard_id not in self.shard_cache:
                shard_file = (
                    self.shard_directory
                    / f"appinfo_{shard_id:02x}.vdf"
                )

                if not shard_file.is_file():
                    return None

                self.shard_cache[shard_id] = (
                    self.load_v42_shard(shard_file)
                )

            shard = self.shard_cache[shard_id]
            entry = shard["entries"].get(target_appid)

            if entry is None:
                return None

            app_data, _ = parse_object(
                shard["data"],
                entry["offset"],
                shard["strings"]
            )

            return app_data.get("appinfo")

        app_position = 16

        while app_position < self.string_table_offset:
            appid, record_size = struct.unpack_from(
                "<II",
                self.data,
                app_position
            )

            if appid == 0:
                break

            if appid == target_appid:
                payload_position = app_position + 68

                app_data, _ = parse_object(
                    self.data,
                    payload_position,
                    self.strings
                )

                return app_data["appinfo"]

            app_position += 8 + record_size

        return None
