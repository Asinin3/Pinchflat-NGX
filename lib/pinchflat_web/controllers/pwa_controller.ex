defmodule PinchflatWeb.PwaController do
  @moduledoc """
  Makes Pinchflat-ngx installable as a web app and receives links from the
  Android share sheet.

  The manifest and service worker are public so the browser can fetch them
  before it has credentials. They contain no instance data. `share/2` runs in
  the authenticated browser pipeline.
  """

  use PinchflatWeb, :controller

  alias PinchflatWeb.ShareTarget

  @background_color "#000000"

  @service_worker """
  // Pinchflat-ngx service worker. Browsers need one to treat the site as an
  // installable app. It has no fetch handler on purpose: every request goes
  // straight to the server, so sign-in prompts and live updates behave exactly
  // as they do in a normal tab.
  self.addEventListener('install', () => self.skipWaiting())
  self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()))
  """

  @doc """
  Serves the web app manifest, including the Android share target.
  """
  def manifest(conn, _params) do
    scope = with_trailing_slash(~p"/")

    manifest = %{
      id: scope,
      name: "Pinchflat-ngx",
      short_name: "Pinchflat",
      description: "Self-hosted YouTube media manager",
      start_url: scope,
      scope: scope,
      display: "standalone",
      background_color: @background_color,
      theme_color: @background_color,
      icons: [
        %{src: ~p"/images/pwa/icon-192.png", sizes: "192x192", type: "image/png", purpose: "any"},
        %{src: ~p"/images/pwa/icon-512.png", sizes: "512x512", type: "image/png", purpose: "any"},
        %{src: ~p"/images/pwa/maskable-192.png", sizes: "192x192", type: "image/png", purpose: "maskable"},
        %{src: ~p"/images/pwa/maskable-512.png", sizes: "512x512", type: "image/png", purpose: "maskable"}
      ],
      share_target: %{
        action: ~p"/share",
        method: "GET",
        enctype: "application/x-www-form-urlencoded",
        params: %{title: "title", text: "text", url: "url"}
      },
      launch_handler: %{client_mode: ["navigate-existing", "auto"]}
    }

    conn
    |> put_resp_header("cache-control", "public, max-age=300")
    |> put_resp_content_type("application/manifest+json")
    |> send_resp(200, Phoenix.json_library().encode!(manifest))
  end

  @doc """
  Serves the minimal service worker that makes the site installable.
  """
  def service_worker(conn, _params) do
    conn
    |> put_resp_header("cache-control", "no-cache")
    |> put_resp_content_type("text/javascript")
    |> send_resp(200, @service_worker)
  end

  @doc """
  Receives a link from the share sheet and opens the New Source form prefilled
  with it.
  """
  def share(conn, params) do
    case ShareTarget.new_source_params(params) do
      {:ok, prefill} ->
        redirect(conn, to: ~p"/sources/new?#{prefill}")

      :error ->
        conn
        |> put_flash(:error, "The shared item didn't include a link Pinchflat can add as a source.")
        |> redirect(to: ~p"/sources/new")
    end
  end

  defp with_trailing_slash(path) do
    if String.ends_with?(path, "/"), do: path, else: path <> "/"
  end
end
