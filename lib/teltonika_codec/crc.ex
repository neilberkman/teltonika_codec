defmodule TeltonikaCodec.CRC do
  @moduledoc false

  # CRC-16/IBM (polynomial 0xA001) as specified by Teltonika.

  @spec valid?(binary(), non_neg_integer()) :: boolean()
  def valid?(data, expected), do: compute(data) == expected

  @spec compute(binary()) :: non_neg_integer()
  def compute(data) do
    data
    |> :binary.bin_to_list()
    |> Enum.reduce(0, &crc_byte/2)
    |> Bitwise.band(0xFFFF)
  end

  defp crc_byte(byte, crc) do
    Enum.reduce(0..7, Bitwise.bxor(crc, byte), &crc_bit/2)
  end

  defp crc_bit(_bit, crc) do
    if Bitwise.band(crc, 1) == 1 do
      Bitwise.bxor(Bitwise.bsr(crc, 1), 0xA001)
    else
      Bitwise.bsr(crc, 1)
    end
  end
end
