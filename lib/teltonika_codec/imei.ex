defmodule TeltonikaCodec.IMEI do
  @moduledoc false

  # Parses the IMEI handshake sent by the device on TCP connect.
  #
  # Format: <<length::16, imei::binary-size(length)>>
  # Length is typically 15 (IMEI digits). IMEI is ASCII text.

  @spec parse(binary()) :: {:ok, String.t()} | {:error, atom()}
  def parse(<<length::16, imei::binary-size(length), _rest::binary>>) when length > 0 do
    if String.match?(imei, ~r/^\d{15}$/) do
      {:ok, imei}
    else
      {:error, :invalid_imei_format}
    end
  end

  def parse(_), do: {:error, :malformed_imei_packet}
end
