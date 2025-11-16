defmodule Waffle.Actions.Download do
  @moduledoc ~S"""
  Download files directly from storage.

  While generating URLs is useful for serving files through a web server
  or CDN, sometimes you need to retrieve the actual file content directly
  in your application. The download action facilitates this by fetching
  the file binary from storage.

      # Given some user record
      user = %{id: 1}

      Avatar.store({%Plug.Upload{}, user}) #=> {:ok, "selfie.png"}

      # To download a file (defaults to the first version):
      Avatar.download({"selfie.png", user})
      #=> {:ok, <<binary>>, "image/png"}

      # To specify the version of the upload:
      Avatar.download({"selfie.png", user}, :thumb)
      #=> {:ok, <<binary>>, "image/png"}

      # Error handling:
      Avatar.download({"missing.png", user})
      #=> {:error, :enoent}

  The download function returns a tuple with three elements:
  - `:ok` or `:error` atom
  - The binary content of the file (on success)
  - The content type of the file (on success)

  ## Use Cases

  **Direct File Access**

  When you need to process, transform, or analyze files server-side:

      {:ok, binary, content_type} = Avatar.download({user.avatar, user}, :original)
      # Process the binary data...

  **File Proxying**

  When you want to serve files through your application with custom
  authentication or authorization:

      def show(conn, %{"id" => id}) do
        user = Repo.get!(User, id)
        {:ok, binary, content_type} = Avatar.download({user.avatar, user})

        conn
        |> put_resp_content_type(content_type)
        |> send_resp(200, binary)
      end

  **File Migration**

  When copying files between storage backends:

      {:ok, binary, _} = OldAvatar.download({file, scope})
      NewAvatar.store({%{binary: binary, filename: "avatar.png"}, scope})

  """

  alias Waffle.Actions.Download
  alias Waffle.Definition.Versioning

  defmacro __using__(_) do
    quote do
      def download(file), do: download(file, nil)
      def download(file, version), do: Download.download(__MODULE__, file, version)

      defoverridable [{:download, 2}]
    end
  end

  # Handle nil file
  def download(_definition, nil, _version), do: {:error, :no_file}

  # Apply default version if not specified
  def download(definition, file, nil),
    do: download(definition, file, Enum.at(definition.__versions(), 0))

  # Transform standalone file into a tuple of {file, scope}
  def download(definition, file, version) when is_binary(file) or is_map(file),
    do: download(definition, {file, nil}, version)

  # Transform file-path into a map with a file_name key
  def download(definition, {file, scope}, version) when is_binary(file) do
    download(definition, {%{file_name: file}, scope}, version)
  end

  def download(definition, {file, scope}, version) do
    fetch(definition, version, {file, scope})
  end

  #
  # Private
  #

  defp fetch(_definition, _version, {nil, _scope}) do
    {:error, :no_file}
  end

  defp fetch(definition, version, file_and_scope) do
    case Versioning.resolve_file_name(definition, version, file_and_scope) do
      nil -> {:error, :no_file}
      _ -> definition.__storage().download(definition, version, file_and_scope)
    end
  end
end
