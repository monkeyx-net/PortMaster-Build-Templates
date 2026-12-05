//! Drop client API: the same requests as the desktop client (desktop/src-tauri/remote in Drop-OSS/drop).

use jsonwebtoken::{Algorithm, EncodingKey, Header};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::cell::Cell;
use std::io::Read;
use std::path::Path;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const CONFIG: &str = "drop.json";
const THUMB_W: u32 = 192;
const THUMB_H: u32 = 256;

#[derive(Serialize, Deserialize, Clone)]
#[serde(rename_all = "camelCase")]
pub struct Auth {
    pub private: String,
    pub certificate: String,
    pub client_id: String,
}

#[derive(Serialize, Deserialize, Default)]
pub struct Config {
    pub server: Option<String>,
    pub auth: Option<Auth>,
    pub user: Option<Value>,
}

impl Config {
    pub fn load(data: &Path) -> Self {
        std::fs::read(data.join(CONFIG))
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_default()
    }

    pub fn save(&self, data: &Path) -> Result<(), String> {
        write_atomic(&data.join(CONFIG), serde_json::to_string_pretty(self).unwrap().as_bytes())
    }
}

pub fn write_atomic(path: &Path, bytes: &[u8]) -> Result<(), String> {
    let tmp = path.with_extension("tmp");
    std::fs::write(&tmp, bytes)
        .and_then(|_| std::fs::rename(&tmp, path))
        .map_err(|e| format!("{}: {e}", path.display()))
}

/// "drop.lan:3000" -> "http://drop.lan:3000/"
pub fn normalize_url(url: &str) -> Result<String, String> {
    let url = url.trim();
    if url.is_empty() {
        return Err("No server address".into());
    }
    let mut url = if url.contains("://") { url.to_string() } else { format!("http://{url}") };
    if !url.ends_with('/') {
        url.push('/');
    }
    Ok(url)
}

pub enum Error {
    /// The server answered with an error status
    Status(u16, String),
    /// No answer (offline, DNS, TLS)
    Transport(String),
}

impl From<Error> for String {
    fn from(e: Error) -> String {
        match e {
            Error::Status(_, m) | Error::Transport(m) => m,
        }
    }
}

fn map_err(e: ureq::Error) -> Error {
    match e {
        ureq::Error::Status(code, resp) => {
            let body: Value = resp.into_json().unwrap_or(Value::Null);
            let msg = ["message", "statusMessage"]
                .iter()
                .find_map(|k| body[k].as_str())
                .map(str::to_owned)
                .unwrap_or_else(|| format!("Server error {code}"));
            Error::Status(code, msg)
        }
        ureq::Error::Transport(t) => Error::Transport(format!("Cannot reach the server: {t}")),
    }
}

pub struct Client {
    base: String,
    agent: ureq::Agent,
    auth: Option<Auth>,
    /// Server clock minus ours: handhelds without an RTC often have the wrong time,
    /// and the signed tokens are only valid for 10 seconds.
    clock_offset: Cell<Option<i64>>,
}

impl Client {
    pub fn new(base: &str) -> Self {
        let agent = ureq::AgentBuilder::new()
            .timeout_connect(Duration::from_secs(10))
            .timeout_read(Duration::from_secs(60))
            .user_agent(concat!("drop-pm/", env!("CARGO_PKG_VERSION")))
            .build();
        Client { base: base.to_string(), agent, auth: None, clock_offset: Cell::new(None) }
    }

    pub fn with_auth(mut self, auth: Option<Auth>) -> Self {
        self.auth = auth;
        self
    }

    fn url(&self, path: &str) -> String {
        format!("{}{}", self.base, path.trim_start_matches('/'))
    }

    /// GET api/v1/: {"appName": "Drop", "version", "serverName", ...}
    pub fn healthcheck(&self) -> Result<Value, String> {
        let resp = self.agent.get(&self.url("api/v1/")).call().map_err(map_err)?;
        if let Some(server) = resp.header("Date").and_then(parse_http_date) {
            self.clock_offset.set(Some(server - now()));
        }
        let info: Value = resp.into_json().map_err(|_| "Not a Drop server".to_string())?;
        if info["appName"] != "Drop" {
            return Err("Not a Drop server".into());
        }
        Ok(info)
    }

    fn authorization(&self) -> Result<String, Error> {
        let auth = self.auth.as_ref().ok_or(Error::Status(401, "Not signed in".into()))?;
        if self.clock_offset.get().is_none() {
            self.healthcheck().map_err(Error::Transport)?;
        }
        let t = now() + self.clock_offset.get().unwrap_or(0);
        let claims = json!({ "nbf": t, "exp": t + 10 });
        let key = EncodingKey::from_ec_pem(auth.private.as_bytes())
            .map_err(|e| Error::Status(401, format!("Bad device key, sign in again: {e}")))?;
        let jwt = jsonwebtoken::encode(&Header::new(Algorithm::ES384), &claims, &key)
            .map_err(|e| Error::Status(401, format!("Cannot sign request: {e}")))?;
        Ok(format!("JWT {} {}", auth.client_id, jwt))
    }

    pub fn get(&self, path: &str) -> Result<Value, Error> {
        let resp = self.agent.get(&self.url(path)).set("Authorization", &self.authorization()?).call().map_err(map_err)?;
        resp.into_json().map_err(|e| Error::Transport(format!("Bad response from server: {e}")))
    }

    pub fn get_json(&self, path: &str) -> Result<Value, String> {
        self.get(path).map_err(String::from)
    }

    pub fn get_bytes(&self, path: &str) -> Result<Vec<u8>, String> {
        let resp = self.agent.get(&self.url(path)).set("Authorization", &self.authorization()?).call().map_err(map_err)?;
        let mut buf = Vec::new();
        resp.into_reader().take(32 << 20).read_to_end(&mut buf).map_err(|e| e.to_string())?;
        Ok(buf)
    }

    /// Code sign-in: the server hands out a short code, the user enters it under
    /// "Authorize client" in Drop's web UI, and the server sends a token over a websocket.
    pub fn login_with_code(&self) -> Result<Auth, String> {
        let body = json!({
            "name": format!("{} (PortMaster)", hostname()),
            "platform": "linux",
            "capabilities": { "cloudSaves": {}, "trackPlaytime": {} },
            "mode": "code",
        });
        let code = self
            .agent
            .post(&self.url("api/v1/client/auth/initiate"))
            .send_json(body)
            .map_err(map_err)?
            .into_string()
            .map_err(|e| e.to_string())?;
        let code = code.trim().trim_matches('"').to_string();
        crate::emit(json!({"event": "code", "code": code}));

        let token = self.wait_for_token(&code)?;
        let (client_id, token) = token.split_once('/').ok_or("Bad token from server")?;
        let auth: Auth = self
            .agent
            .post(&self.url("api/v1/client/auth/handshake"))
            .send_json(json!({ "clientId": client_id, "token": token }))
            .map_err(map_err)?
            .into_json::<HandshakeResponse>()
            .map_err(|e| format!("Bad handshake response: {e}"))?
            .into();
        Ok(auth)
    }

    fn wait_for_token(&self, code: &str) -> Result<String, String> {
        use tungstenite::client::IntoClientRequest;
        use tungstenite::Message;

        let ws_url = self.url("api/v1/client/auth/code/ws").replacen("http", "ws", 1);
        let mut req = ws_url.into_client_request().map_err(|e| e.to_string())?;
        req.headers_mut().insert("Authorization", code.parse().map_err(|_| "Bad code")?);
        let (mut socket, _) = tungstenite::connect(req).map_err(|e| format!("Cannot wait for sign-in: {e}"))?;
        loop {
            match socket.read().map_err(|e| format!("Sign-in connection lost: {e}"))? {
                Message::Text(text) => {
                    let msg: Value = serde_json::from_str(&text).map_err(|e| e.to_string())?;
                    let value = msg["value"].as_str().unwrap_or_default().to_string();
                    return match msg["type"].as_str() {
                        Some("token") => Ok(value),
                        _ => Err(if value.is_empty() { "Sign-in refused".into() } else { value }),
                    };
                }
                Message::Close(_) => return Err("Sign-in code expired".into()),
                _ => {}
            }
        }
    }
}

#[derive(Deserialize)]
struct HandshakeResponse {
    private: String,
    certificate: String,
    id: String,
}

impl From<HandshakeResponse> for Auth {
    fn from(h: HandshakeResponse) -> Self {
        Auth { private: h.private, certificate: h.certificate, client_id: h.id }
    }
}

/// Decode any supported image and save it as a PNG that fits THUMB_W x THUMB_H
pub fn save_thumbnail(bytes: &[u8], path: &Path) -> Result<(), String> {
    let img = image::load_from_memory(bytes).map_err(|e| e.to_string())?;
    let img = img.resize(THUMB_W, THUMB_H, image::imageops::FilterType::Triangle);
    let tmp = path.with_extension("tmp");
    img.save_with_format(&tmp, image::ImageFormat::Png)
        .and_then(|_| std::fs::rename(&tmp, path).map_err(Into::into))
        .map_err(|e| e.to_string())
}

fn now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs() as i64).unwrap_or(0)
}

fn hostname() -> String {
    std::fs::read_to_string("/proc/sys/kernel/hostname")
        .map(|s| s.trim().to_string())
        .ok()
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "handheld".into())
}

/// "Sat, 05 Dec 2026 10:20:30 GMT" -> Unix time
fn parse_http_date(s: &str) -> Option<i64> {
    let parts: Vec<&str> = s.split_whitespace().collect();
    let [_, day, mon, year, time, ..] = parts.as_slice() else { return None };
    const MONTHS: [&str; 12] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    let m = MONTHS.iter().position(|x| x == mon)? as i64 + 1;
    let (d, y): (i64, i64) = (day.parse().ok()?, year.parse().ok()?);
    let hms: Vec<i64> = time.split(':').map(|x| x.parse().ok()).collect::<Option<_>>()?;
    let [h, mi, sec] = hms.as_slice() else { return None };
    // days from civil (Howard Hinnant)
    let y2 = if m <= 2 { y - 1 } else { y };
    let era = y2.div_euclid(400);
    let yoe = y2 - era * 400;
    let doy = (153 * (if m > 2 { m - 3 } else { m + 9 }) + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    let days = era * 146097 + doe - 719468;
    Some(days * 86400 + h * 3600 + mi * 60 + sec)
}

#[cfg(test)]
mod tests {
    #[test]
    fn http_date() {
        assert_eq!(super::parse_http_date("Thu, 01 Jan 1970 00:00:00 GMT"), Some(0));
        assert_eq!(super::parse_http_date("Sat, 05 Dec 2026 10:20:30 GMT"), Some(1796466030));
    }

    #[test]
    fn url() {
        assert_eq!(super::normalize_url(" drop.lan:3000 ").ok().as_deref(), Some("http://drop.lan:3000/"));
        assert_eq!(super::normalize_url("https://d.example/").ok().as_deref(), Some("https://d.example/"));
    }
}
