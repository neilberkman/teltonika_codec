defmodule TeltonikaCodec.CRCTest do
  use ExUnit.Case, async: true

  alias TeltonikaCodec.CRC

  # Extract data and CRC from known-good packets for verification

  @codec8_hex "000000000000003608010000016B40D8EA30010000000000000000000000000000000105021503010101425E0F01F10000601A014E0000000000000000010000C7CF"
  @codec8_2_hex "000000000000002808010000016B40D9AD80010000000000000000000000000000000103021503010101425E100000010000F22A"
  @codec8_3_hex "000000000000004308020000016B40D57B480100000000000000000000000000000001010101000000000000016B40D5C198010000000000000000000000000000000101010101000000020000252C"

  describe "compute/1" do
    test "matches CRC for Codec 8 test vector 1" do
      packet = Base.decode16!(@codec8_hex)
      <<0::32, data_length::32, data::binary-size(data_length), expected_crc::32>> = packet
      assert CRC.compute(data) == expected_crc
    end

    test "matches CRC for Codec 8 test vector 2" do
      packet = Base.decode16!(@codec8_2_hex)
      <<0::32, data_length::32, data::binary-size(data_length), expected_crc::32>> = packet
      assert CRC.compute(data) == expected_crc
    end

    test "matches CRC for Codec 8 test vector 3" do
      packet = Base.decode16!(@codec8_3_hex)
      <<0::32, data_length::32, data::binary-size(data_length), expected_crc::32>> = packet
      assert CRC.compute(data) == expected_crc
    end
  end

  describe "valid?/2" do
    test "returns true for matching CRC" do
      packet = Base.decode16!(@codec8_hex)
      <<0::32, data_length::32, data::binary-size(data_length), crc::32>> = packet
      assert CRC.valid?(data, crc)
    end

    test "returns false for mismatched CRC" do
      packet = Base.decode16!(@codec8_hex)
      <<0::32, data_length::32, data::binary-size(data_length), _crc::32>> = packet
      refute CRC.valid?(data, 0xDEAD)
    end
  end
end
