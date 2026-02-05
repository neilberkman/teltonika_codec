defmodule TeltonikaCodecTest do
  use ExUnit.Case, async: true

  doctest TeltonikaCodec

  # Official Teltonika wiki test vectors (Codec 8)
  # https://wiki.teltonika-gps.com/view/Codec

  # Codec 8: Single record, 5 IO elements, zero GPS
  @codec8_1_hex "000000000000003608010000016B40D8EA30010000000000000000000000000000000105021503010101425E0F01F10000601A014E0000000000000000010000C7CF"

  # Codec 8: Single record, 3 IO elements, zero GPS
  @codec8_2_hex "000000000000002808010000016B40D9AD80010000000000000000000000000000000103021503010101425E100000010000F22A"

  # Codec 8: Two records, 1 IO element each, zero GPS
  @codec8_3_hex "000000000000004308020000016B40D57B480100000000000000000000000000000001010101000000000000016B40D5C198010000000000000000000000000000000101010101000000020000252C"

  # Codec 8: Single record with real GPS: Kutaisi, Georgia (42.3737370, 42.3737370)
  @codec8_gps_hex "000000000000003008010000019078358db0011941b81a1941b81a02db0106050000ef0603ef01f00101000342314a43103109002b0000010000c897"

  # Codec 8 Extended: Single record, zero GPS
  @codec8e_hex "000000000000004A8E010000016B412CEE000100000000000000000000000000000000010005000100010100010011001D00010010015E2C880002000B000000003544C87A000E000000001DD7E06A00000100002994"

  # Codec 16: Two records, zero GPS
  @codec16_hex "000000000000005F10020000016BDBC7833000000000000000000000000000000000000B05040200010000030002000B00270042563A00000000016BDBC7871800000000000000000000000000000000000B05040200010000030002000B00260042563A00000200005FB3"

  describe "parse_imei/1" do
    test "parses valid 15-digit IMEI" do
      imei = "352093085698206"
      packet = <<byte_size(imei)::16, imei::binary>>
      assert {:ok, ^imei} = TeltonikaCodec.parse_imei(packet)
    end

    test "rejects IMEI with wrong length" do
      imei = "12345"
      packet = <<byte_size(imei)::16, imei::binary>>
      assert {:error, :invalid_imei_format} = TeltonikaCodec.parse_imei(packet)
    end

    test "rejects IMEI with non-digit characters" do
      imei = "35209308569820A"
      packet = <<byte_size(imei)::16, imei::binary>>
      assert {:error, :invalid_imei_format} = TeltonikaCodec.parse_imei(packet)
    end

    test "rejects empty data" do
      assert {:error, :malformed_imei_packet} = TeltonikaCodec.parse_imei(<<>>)
    end

    test "rejects zero-length IMEI" do
      assert {:error, :malformed_imei_packet} = TeltonikaCodec.parse_imei(<<0::16>>)
    end
  end

  describe "parse_packet/1 - Codec 8" do
    test "parses single record with 5 IO elements" do
      packet = Base.decode16!(@codec8_1_hex)
      assert {:ok, [record]} = TeltonikaCodec.parse_packet(packet)

      assert record.latitude == 0.0
      assert record.longitude == 0.0
      assert record.altitude == 0
      assert record.speed == 0
      assert record.satellites == 0
      assert record.priority == :high
      assert record.timestamp == ~U[2019-06-10 10:04:46.000Z]
      assert record.io_elements.total_count == 5
    end

    test "parses single record with 3 IO elements" do
      packet = Base.decode16!(@codec8_2_hex)
      assert {:ok, [record]} = TeltonikaCodec.parse_packet(packet)

      assert record.latitude == 0.0
      assert record.longitude == 0.0
      assert record.priority == :high
      assert record.io_elements.total_count == 3
      assert record.timestamp == ~U[2019-06-10 10:05:36.000Z]
      assert Map.has_key?(record.io_elements.elements_1b, 21)
    end

    test "parses two records" do
      packet = Base.decode16!(@codec8_3_hex)
      assert {:ok, records} = TeltonikaCodec.parse_packet(packet)
      assert length(records) == 2

      [record1, record2] = records
      assert record1.timestamp == ~U[2019-06-10 10:01:01.000Z]
      assert record2.timestamp == ~U[2019-06-10 10:01:19.000Z]
      assert record1.io_elements.total_count == 1
      assert record2.io_elements.total_count == 1
    end

    test "parses real GPS coordinates (Kutaisi, Georgia)" do
      packet = Base.decode16!(@codec8_gps_hex, case: :mixed)
      assert {:ok, [record]} = TeltonikaCodec.parse_packet(packet)

      assert_in_delta record.latitude, 42.373737, 0.000001
      assert_in_delta record.longitude, 42.373737, 0.000001
      assert record.altitude == 731
      assert record.heading == 262
      assert record.satellites == 5
      assert record.speed == 0
      assert record.priority == :high
    end
  end

  describe "parse_packet/1 - Codec 8 Extended" do
    test "parses single record" do
      packet = Base.decode16!(@codec8e_hex)
      assert {:ok, [record]} = TeltonikaCodec.parse_packet(packet)

      assert record.latitude == 0.0
      assert record.longitude == 0.0
      assert record.priority == :high
      assert record.timestamp == ~U[2019-06-10 11:36:32.000Z]

      io = record.io_elements
      assert io.event_io_id == 1
      assert io.total_count == 5

      # 1-byte elements: IO ID 1 (DIN1) = 1
      assert io.elements_1b[1] == 1

      # 2-byte elements: IO ID 17 (Axis X) = 29
      assert io.elements_2b[17] == 29

      # 4-byte elements: IO ID 16 (Total Odometer)
      assert Map.has_key?(io.elements_4b, 16)

      # 8-byte elements: IO ID 11 and IO ID 14
      assert Map.has_key?(io.elements_8b, 11)
      assert Map.has_key?(io.elements_8b, 14)
    end
  end

  describe "parse_packet/1 - Codec 16" do
    test "parses two records with generation type" do
      packet = Base.decode16!(@codec16_hex)
      assert {:ok, records} = TeltonikaCodec.parse_packet(packet)
      assert length(records) == 2

      [record1, record2] = records

      # Both records have zero GPS
      assert record1.latitude == 0.0
      assert record1.longitude == 0.0
      assert record2.latitude == 0.0
      assert record2.longitude == 0.0

      # Check generation type
      assert record1.io_elements.generation_type == :on_change
      assert record2.io_elements.generation_type == :on_change

      # Check event IO ID (2-byte)
      assert record1.io_elements.event_io_id == 11
      assert record2.io_elements.event_io_id == 11

      # Check IO element counts
      assert record1.io_elements.total_count == 4
      assert record2.io_elements.total_count == 4

      # Record 1: IO ID 11 = 0x27 (39)
      assert record1.io_elements.elements_2b[11] == 0x27

      # Record 2: IO ID 11 = 0x26 (38)
      assert record2.io_elements.elements_2b[11] == 0x26

      # IO ID 66 (External Voltage) = 0x563A in both
      assert record1.io_elements.elements_2b[66] == 0x563A
      assert record2.io_elements.elements_2b[66] == 0x563A
    end
  end

  describe "parse_packet/1 - error cases" do
    test "rejects packet with wrong preamble" do
      assert {:error, :malformed_packet} = TeltonikaCodec.parse_packet(<<1, 2, 3, 4, 0::32>>)
    end

    test "rejects packet with wrong CRC" do
      packet = Base.decode16!(@codec8_2_hex)
      <<head::binary-size(byte_size(packet) - 1), _last>> = packet
      corrupted = head <> <<0xFF>>
      assert {:error, :crc_mismatch} = TeltonikaCodec.parse_packet(corrupted)
    end

    test "rejects empty data" do
      assert {:error, :malformed_packet} = TeltonikaCodec.parse_packet(<<>>)
    end

    test "returns incomplete for truncated packet" do
      assert {:error, :incomplete_packet} =
               TeltonikaCodec.parse_packet(<<0::32, 100::32, 1, 2, 3>>)
    end

    test "rejects unsupported codec ID" do
      # Build a packet with codec ID 0xFF
      data = <<0xFF, 0x00>>
      crc = TeltonikaCodec.CRC.compute(data)
      packet = <<0::32, byte_size(data)::32, data::binary, crc::32>>
      assert {:error, :unsupported_codec} = TeltonikaCodec.parse_packet(packet)
    end
  end

  describe "check_packet/1" do
    test "returns :incomplete for partial preamble" do
      assert :incomplete = TeltonikaCodec.check_packet(<<0, 0, 0>>)
    end

    test "returns :incomplete for header without full data" do
      assert :incomplete = TeltonikaCodec.check_packet(<<0::32, 100::32, 1, 2, 3>>)
    end

    test "returns {:complete, packet, rest} for full packet with trailing data" do
      packet = Base.decode16!(@codec8_2_hex)
      trailing = <<0xFF, 0xFF>>
      buffer = packet <> trailing

      assert {:complete, ^packet, ^trailing} = TeltonikaCodec.check_packet(buffer)
    end

    test "returns {:complete, packet, <<>>} when buffer is exact size" do
      packet = Base.decode16!(@codec8_2_hex)
      assert {:complete, ^packet, <<>>} = TeltonikaCodec.check_packet(packet)
    end

    test "returns error for invalid preamble" do
      assert {:error, :invalid_preamble} =
               TeltonikaCodec.check_packet(<<1, 2, 3, 4, 0, 0, 0, 10>>)
    end
  end

  describe "ack/1" do
    test "returns 4-byte big-endian record count" do
      assert <<0, 0, 0, 1>> = TeltonikaCodec.ack(1)
      assert <<0, 0, 0, 2>> = TeltonikaCodec.ack(2)
      assert <<0, 0, 0, 0>> = TeltonikaCodec.ack(0)
    end
  end

  describe "imei_accept/0 and imei_reject/0" do
    test "accept is 0x01" do
      assert <<1>> = TeltonikaCodec.imei_accept()
    end

    test "reject is 0x00" do
      assert <<0>> = TeltonikaCodec.imei_reject()
    end
  end
end
