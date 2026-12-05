//! drop-pm: headless client for a Drop server (https://droposs.org), driven by the
//! Love2D front end of the PortMaster port.
//!
//! Usage: drop-pm --data DIR <command> [args]
//!   server URL   check that URL is a Drop server and remember it
//!   status       server, sign-in state and user
//!   login        code sign-in: prints the code, waits until it is authorized on another device
//!   library      writes DIR/library.json and caches cover art as DIR/covers/<object>.png
//!   logout       forget this device's credentials
//!
//! Every command prints JSON lines to stdout ({"event": ...}) and ends with
//! {"event":"done",...} (exit 0) or {"event":"error","message":...} (exit 1).

mod api;

use api::{Client, Config};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::process::ExitCode;

pub fn emit(v: Value) {
    println!("{v}");
}

fn usage() -> String {
    "usage: drop-pm --data DIR (server URL | status | login | library | logout)".into()
}

fn run(args: &[String]) -> Result<(), String> {
    let (data, rest) = match args {
        [flag, dir, rest @ ..] if flag == "--data" => (PathBuf::from(dir), rest),
        _ => return Err(usage()),
    };
    std::fs::create_dir_all(&data).map_err(|e| format!("{}: {e}", data.display()))?;
    let mut config = Config::load(&data);

    match rest {
        [cmd, url] if cmd == "server" => {
            let url = api::normalize_url(url)?;
            let info = Client::new(&url).healthcheck()?;
            if config.server.as_deref() != Some(url.as_str()) {
                config.auth = None;
                config.user = None;
            }
            config.server = Some(url.clone());
            config.save(&data)?;
            emit(json!({"event": "done", "server": url, "serverName": info["serverName"], "version": info["version"]}));
        }
        [cmd] if cmd == "status" => status(&data, &mut config)?,
        [cmd] if cmd == "login" => {
            let client = client(&config)?;
            let auth = client.login_with_code()?;
            config.auth = Some(auth);
            let user = client.with_auth(config.auth.clone()).get_json("api/v1/client/user")?;
            config.user = Some(user.clone());
            config.save(&data)?;
            emit(json!({"event": "done", "user": user}));
        }
        [cmd] if cmd == "library" => library(&data, &config)?,
        [cmd] if cmd == "logout" => {
            config.auth = None;
            config.user = None;
            config.save(&data)?;
            emit(json!({"event": "done"}));
        }
        _ => return Err(usage()),
    }
    Ok(())
}

fn client(config: &Config) -> Result<Client, String> {
    let server = config.server.as_deref().ok_or("No server set")?;
    Ok(Client::new(server).with_auth(config.auth.clone()))
}

fn status(data: &Path, config: &mut Config) -> Result<(), String> {
    let Some(server) = config.server.clone() else {
        emit(json!({"event": "done", "server": null, "signedIn": false}));
        return Ok(());
    };
    if config.auth.is_none() {
        emit(json!({"event": "done", "server": server, "signedIn": false}));
        return Ok(());
    }
    match client(config)?.get("api/v1/client/user") {
        Ok(user) => {
            config.user = Some(user.clone());
            config.save(data)?;
            emit(json!({"event": "done", "server": server, "signedIn": true, "user": user}));
        }
        // The server rejected this device (revoked, or the server was reset)
        Err(api::Error::Status(code, _)) if code == 401 || code == 403 => {
            emit(json!({"event": "done", "server": server, "signedIn": false, "reauth": true}));
        }
        Err(api::Error::Status(_, msg)) => return Err(msg),
        Err(api::Error::Transport(_)) => {
            emit(json!({"event": "done", "server": server, "signedIn": true, "offline": true, "user": config.user}));
        }
    }
    Ok(())
}

fn library(data: &Path, config: &Config) -> Result<(), String> {
    let client = client(config)?;
    if config.auth.is_none() {
        return Err("Not signed in".into());
    }
    let mut games: Vec<Value> = Vec::new();
    let mut seen = std::collections::HashSet::new();
    let mut add = |g: &Value| {
        if let Some(id) = g["id"].as_str() {
            if seen.insert(id.to_string()) {
                games.push(g.clone());
            }
        }
    };
    for g in client.get_json("api/v1/client/user/library")?.as_array().into_iter().flatten() {
        add(g);
    }
    for c in client.get_json("api/v1/client/collection")?.as_array().into_iter().flatten() {
        for e in c["entries"].as_array().into_iter().flatten() {
            add(&e["game"]);
        }
    }

    let covers = data.join("covers");
    std::fs::create_dir_all(&covers).map_err(|e| e.to_string())?;
    let mut list: Vec<Value> = games
        .iter()
        .map(|g| {
            let cover = g["mCoverObjectId"].as_str().filter(|s| !s.is_empty());
            json!({
                "id": g["id"],
                "name": g["mName"],
                "shortDescription": g["mShortDescription"],
                "description": g["mDescription"],
                "coverObject": cover,
                "cover": cover.map(|c| format!("covers/{c}.png")),
            })
        })
        .collect();
    list.sort_by_key(|g| g["name"].as_str().unwrap_or("").to_lowercase());

    let total = list.len();
    for (i, g) in list.iter_mut().enumerate() {
        emit(json!({"event": "progress", "current": i + 1, "total": total, "name": g["name"]}));
        let Some(object) = g["coverObject"].as_str().map(str::to_owned) else { continue };
        let path = covers.join(format!("{object}.png"));
        if path.exists() {
            continue;
        }
        // A missing or undecodable cover only loses the picture
        if let Err(e) = client.get_bytes(&format!("api/v1/client/object/{object}")).and_then(|b| api::save_thumbnail(&b, &path)) {
            eprintln!("cover {object}: {e}");
            g["cover"] = Value::Null;
        }
    }

    api::write_atomic(&data.join("library.json"), serde_json::to_string_pretty(&list).unwrap().as_bytes())?;
    emit(json!({"event": "done", "count": total}));
    Ok(())
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match run(&args) {
        Ok(()) => ExitCode::SUCCESS,
        Err(message) => {
            emit(json!({"event": "error", "message": message}));
            ExitCode::FAILURE
        }
    }
}
