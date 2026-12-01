local M = {}

local function append_args(cmd, extra_args)
  if extra_args and extra_args ~= "" then
    return cmd .. " " .. extra_args
  end
  return cmd
end

local function run_compiled_bin(ctx)
  return append_args(ctx.escaped_bin, ctx.extra_args)
end

local function normalize_dir(path)
  local normalized = vim.fn.fnamemodify(path, ":p"):gsub("/+$", "")
  if normalized == "" then
    return "/"
  end
  return normalized
end

local function is_subpath(path, dir)
  if dir == "/" then
    return path:sub(1, 1) == "/"
  end
  return path:sub(1, #dir + 1) == dir .. "/"
end

local function read_file_lines(path)
  local abs = vim.fn.fnamemodify(path, ":p")
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":p") == abs then
      return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    end
  end
  local ok, lines = pcall(vim.fn.readfile, abs)
  if ok and type(lines) == "table" then
    return lines
  end
  return {}
end

local function read_file_text(path)
  return table.concat(read_file_lines(path), "\n")
end

local function strip_c_comments(text)
  text = text:gsub("/%*.-%*/", " ")
  text = text:gsub("//[^\r\n]*", "")
  return text
end

local function has_java_main(path)
  local text = strip_c_comments(read_file_text(path))
  return text:find("static%s+void%s+main%s*%(") ~= nil or text:find("%f[%w_]void%s+main%s*%(") ~= nil
end

local function detect_java_main_class(path, stem)
  local text = strip_c_comments(read_file_text(path))
  local pkg = text:match("%f[%w_]package%s+([%w_.]+)%s*;")
  local class_name = stem

  if not text:find("%f[%w_]class%s+" .. vim.pesc(stem) .. "%f[^%w_]") then
    local found_classes = {}
    for cls in text:gmatch("%f[%w_]class%s+([%w_]+)") do
      table.insert(found_classes, cls)
    end
    if #found_classes == 1 then
      class_name = found_classes[1]
    elseif #found_classes > 1 then
      local main_pos = text:find("static%s+void%s+main%s*%(") or text:find("%f[%w_]void%s+main%s*%(")
      if main_pos then
        local best_cls = nil
        for pos, cls in text:gmatch("()%f[%w_]class%s+([%w_]+)") do
          if pos < main_pos then
            best_cls = cls
          end
        end
        if best_cls then
          class_name = best_cls
        end
      end
    end
  end

  if pkg and pkg ~= "" then
    return pkg .. "." .. class_name
  end
  return class_name
end

local function detect_asm_mode(path, ext)
  local text = strip_c_comments(read_file_text(path))
  if ext ~= "S" then
    text = text:gsub("#[^\r\n]*", "")
  end
  text = text:gsub(";[^\r\n]*", "")

  local has_start = text:find("%f[%w_]_start%s*:") ~= nil
    or text:find("%.globa?l%s+_start%f[^%w_]") ~= nil
  local has_main = text:find("%f[%w_]main%s*:") ~= nil
    or text:find("%.globa?l%s+main%f[^%w_]") ~= nil

  if ext == "S" then
    if has_start and not has_main then
      return "gcc_cpp_nostdlib"
    end
    return "gcc_cpp"
  end

  if has_start and not has_main then
    return "as_ld"
  end
  return "gcc_gas"
end

-- Para escalar este sistema a nuevos lenguajes o perfiles de compilación,
-- agrega una nueva entrada en `M.runners` usando el `filetype` como clave.
-- Cada entrada admite:
--   - title (string): Título mostrado en la barra superior de la ventana flotante.
--   - uses_temp_bin (boolean): Si es true, crea un binario temporal y lo elimina al salir.
--   - uses_temp_dir (boolean): Si es true, crea un directorio temporal y lo elimina al salir.
--   - build (fun(ctx): string?): Comando de compilación opcional (nil para interpretados).
--   - run (fun(ctx): string?): Comando de ejecución opcional (nil para build-only).
M.runners = {
  cpp = {
    title = "C++ (g++)",
    uses_temp_bin = true,
    build = function(ctx)
      return string.format("g++ -std=c++17 -Wall -Wextra %s -o %s", ctx.escaped_file, ctx.escaped_bin)
    end,
    run = run_compiled_bin,
  },
  c = {
    title = "C (gcc)",
    uses_temp_bin = true,
    build = function(ctx)
      return string.format("gcc -Wall -Wextra %s -o %s", ctx.escaped_file, ctx.escaped_bin)
    end,
    run = run_compiled_bin,
  },
  python = {
    title = "Python",
    uses_temp_bin = false,
    run = function(ctx)
      return append_args("python3 " .. ctx.escaped_file, ctx.extra_args)
    end,
  },
  rust = {
    title = "Rust (rustc)",
    uses_temp_bin = true,
    build = function(ctx)
      return string.format("rustc %s -o %s", ctx.escaped_file, ctx.escaped_bin)
    end,
    run = run_compiled_bin,
  },
  javascript = {
    title = "JavaScript (node)",
    uses_temp_bin = false,
    run = function(ctx)
      return append_args("node " .. ctx.escaped_file, ctx.extra_args)
    end,
  },
  sh = {
    title = "Bash",
    uses_temp_bin = false,
    run = function(ctx)
      return append_args("bash " .. ctx.escaped_file, ctx.extra_args)
    end,
  },
  java = {
    title = "Java (javac)",
    uses_temp_dir = true,
    build = function(ctx)
      return string.format("javac -d %s %s", ctx.escaped_temp_dir, ctx.escaped_file)
    end,
    run = function(ctx)
      local main_class = detect_java_main_class(ctx.file, ctx.stem)
      return append_args(
        string.format("java -cp %s %s", ctx.escaped_temp_dir, vim.fn.shellescape(main_class)),
        ctx.extra_args
      )
    end,
  },
  asm = {
    title = "Assembly (GAS)",
    uses_temp_dir = true,
    build = function(ctx)
      local mode = detect_asm_mode(ctx.file, ctx.ext)
      local bin = vim.fn.shellescape(ctx.temp_dir .. "/prog")
      if mode == "gcc_cpp_nostdlib" then
        return string.format("gcc -x assembler-with-cpp -nostdlib -no-pie %s -o %s", ctx.escaped_file, bin)
      elseif mode == "gcc_cpp" then
        return string.format("gcc -x assembler-with-cpp -no-pie %s -o %s", ctx.escaped_file, bin)
      elseif mode == "as_ld" then
        local obj = vim.fn.shellescape(ctx.temp_dir .. "/prog.o")
        return string.format("as %s -o %s && ld %s -o %s", ctx.escaped_file, obj, obj, bin)
      end
      return string.format("gcc -x assembler -no-pie %s -o %s", ctx.escaped_file, bin)
    end,
    run = function(ctx)
      return append_args(vim.fn.shellescape(ctx.temp_dir .. "/prog"), ctx.extra_args)
    end,
  },
}
M.runners.gas = M.runners.asm

local runner_win = nil
local runner_buf = nil
local runner_job = nil
local runner_bin = nil
local runner_temp_dir = nil

local function cleanup_runner_resources(job, bin, temp_dir)
  if job and job > 0 then
    pcall(vim.fn.jobstop, job)
  end
  if bin and bin ~= "" and vim.fn.filereadable(bin) == 1 then
    pcall(vim.fn.delete, bin)
  end
  if temp_dir and temp_dir ~= "" and temp_dir ~= "/" and vim.fn.isdirectory(temp_dir) == 1 then
    pcall(vim.fn.delete, temp_dir, "rf")
  end
end

---Cierra la ventana flotante del ejecutor y limpia proceso y recursos temporales.
function M.close()
  local win = runner_win
  local job = runner_job
  local bin = runner_bin
  local temp_dir = runner_temp_dir

  runner_win = nil
  runner_buf = nil
  runner_job = nil
  runner_bin = nil
  runner_temp_dir = nil

  cleanup_runner_resources(job, bin, temp_dir)

  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_win_close, win, true)
  end
end

local function build_runner_script(runner, ctx)
  local lines = {}
  local has_cleanup = ctx.escaped_bin ~= nil or ctx.escaped_temp_dir ~= nil

  if has_cleanup then
    table.insert(lines, "cleanup() {")
    if ctx.escaped_bin then
      table.insert(lines, "  rm -f " .. ctx.escaped_bin)
    end
    if ctx.escaped_temp_dir then
      table.insert(lines, "  rm -rf " .. ctx.escaped_temp_dir)
    end
    table.insert(lines, "}")
    table.insert(lines, "trap cleanup EXIT INT TERM HUP")
  end

  local build_cmd = runner.build and runner.build(ctx) or nil
  local run_cmd = runner.run and runner.run(ctx) or nil

  if build_cmd then
    table.insert(lines, string.format('printf "\\033[1;34m==> Compilando %s...\\033[0m\\n"', ctx.escaped_label))
    table.insert(lines, build_cmd)
    table.insert(lines, "build_status=$?")
    table.insert(lines, "if [ $build_status -ne 0 ]; then")
    table.insert(lines, '  printf "\\n\\033[1;31m✘ Error de compilación (código %d)\\033[0m\\n" "$build_status"')
    if has_cleanup then
      table.insert(lines, "  cleanup")
    end
    table.insert(lines, '  printf "\\nPresiona [Enter] para cerrar..."')
    table.insert(lines, "  read -r _")
    table.insert(lines, "  exit $build_status")
    table.insert(lines, "fi")
    if run_cmd then
      table.insert(lines, 'printf "\\033[1;32m✔ Compilación exitosa. Ejecutando...\\033[0m\\n\\n"')
    else
      if has_cleanup then
        table.insert(lines, "cleanup")
      end
      table.insert(lines, 'printf "\\n\\033[90m────────────────────────────────────────\\033[0m\\n"')
      table.insert(lines, 'printf "\\033[1;32m✔ Compilación finalizada (código 0)\\033[0m\\n"')
      table.insert(lines, 'printf "Presiona [Enter] para salir y limpiar..."')
      table.insert(lines, "read -r _")
      return table.concat(lines, "\n")
    end
  elseif run_cmd then
    table.insert(lines, string.format('printf "\\033[1;34m==> Ejecutando %s...\\033[0m\\n\\n"', ctx.escaped_label))
  end

  if run_cmd then
    table.insert(lines, run_cmd)
    table.insert(lines, "run_status=$?")
    if has_cleanup then
      table.insert(lines, "cleanup")
    end
    table.insert(lines, 'printf "\\n\\033[90m────────────────────────────────────────\\033[0m\\n"')
    table.insert(lines, "if [ $run_status -eq 0 ]; then")
    table.insert(lines, '  printf "\\033[1;32m✔ Ejecución finalizada (código 0)\\033[0m\\n"')
    table.insert(lines, "else")
    table.insert(lines, '  printf "\\033[1;33m⚠ Ejecución finalizada (código %d)\\033[0m\\n" "$run_status"')
    table.insert(lines, "fi")
    table.insert(lines, 'printf "Presiona [Enter] para salir y limpiar..."')
    table.insert(lines, "read -r _")
  end

  return table.concat(lines, "\n")
end

local function launch_runner(spec, ctx)
  M.close()

  local temp_dir = nil
  if spec.uses_temp_dir then
    temp_dir = vim.fn.tempname()
    vim.fn.mkdir(temp_dir, "p")
  end
  ctx.temp_dir = temp_dir
  ctx.escaped_temp_dir = temp_dir and vim.fn.shellescape(temp_dir) or nil

  local width = math.floor(vim.o.columns * 0.80)
  local height = math.floor(vim.o.lines * 0.75)
  local row = math.floor((vim.o.lines - height) / 2) - 1
  local col = math.floor((vim.o.columns - width) / 2)

  runner_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[runner_buf].bufhidden = "wipe"
  runner_bin = ctx.bin
  runner_temp_dir = temp_dir

  runner_win = vim.api.nvim_open_win(runner_buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, row),
    col = math.max(0, col),
    style = "minimal",
    border = "rounded",
    title = string.format("  %s — %s ", spec.title, ctx.label),
    title_pos = "center",
  })

  local bash_script = build_runner_script(spec, ctx)
  local this_buf = runner_buf
  local this_bin = ctx.bin
  local this_temp_dir = temp_dir
  local this_job = nil

  vim.api.nvim_buf_call(this_buf, function()
    this_job = vim.fn.jobstart({ "bash", "-c", bash_script }, {
      term = true,
      cwd = ctx.cwd,
      on_exit = function()
        vim.schedule(function()
          if runner_buf == this_buf then
            M.close()
          else
            cleanup_runner_resources(this_job, this_bin, this_temp_dir)
          end
        end)
      end,
    })
  end)

  runner_job = this_job

  for _, key in ipairs({ "<CR>", "q", "<Esc>" }) do
    vim.keymap.set("n", key, M.close, { buffer = this_buf, nowait = true, silent = true })
  end

  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = this_buf,
    once = true,
    callback = function()
      cleanup_runner_resources(this_job, this_bin, this_temp_dir)
      if runner_buf == this_buf then
        runner_win = nil
        runner_buf = nil
        runner_job = nil
        runner_bin = nil
        runner_temp_dir = nil
      end
    end,
  })

  vim.cmd("startinsert")
end

local function find_java_files(search_dir, exclude_build_dirs)
  if vim.fn.isdirectory(search_dir) ~= 1 then
    return {}
  end
  local files = vim.fs.find(function(name, path)
    if name:sub(-5) ~= ".java" then
      return false
    end
    if exclude_build_dirs then
      if
        path:find("/%.git/")
        or path:find("/target/")
        or path:find("/build/")
        or path:find("/bin/")
        or path:find("/out/")
      then
        return false
      end
    end
    return true
  end, { path = search_dir, type = "file", limit = math.huge })
  table.sort(files)
  return files
end

local function find_java_main_candidates(search_dir, source_file, exclude_build_dirs)
  local candidates = {}
  local seen = {}
  local prioritized = nil

  for _, file in ipairs(find_java_files(search_dir, exclude_build_dirs)) do
    if has_java_main(file) then
      local cls = detect_java_main_class(file, vim.fn.fnamemodify(file, ":t:r"))
      if not seen[cls] then
        seen[cls] = true
        if source_file and vim.fn.fnamemodify(file, ":p") == source_file then
          prioritized = cls
        else
          table.insert(candidates, cls)
        end
      end
    end
  end

  if prioritized then
    table.insert(candidates, 1, prioritized)
  end
  return candidates
end

local function detect_maven_project(dir, source_file)
  local pom_path = dir .. "/pom.xml"
  if vim.fn.filereadable(pom_path) ~= 1 or vim.fn.executable("mvn") ~= 1 then
    return nil
  end

  local pom = read_file_text(pom_path):gsub("<!%-%-.-%-%->", "")
  local main_class = pom:match("<mainClass>%s*([^<%s]+)%s*</mainClass>")

  if pom:find("spring%-boot%-maven%-plugin") then
    return {
      root = dir,
      kind = "maven_spring_boot",
      title = "Java (Maven Spring Boot)",
      uses_temp_dir = false,
      main_class = main_class,
      run = function(ctx)
        if ctx.extra_args ~= "" then
          return "mvn spring-boot:run -Dspring-boot.run.arguments=" .. vim.fn.shellescape(ctx.extra_args)
        end
        return "mvn spring-boot:run"
      end,
    }
  end

  if pom:find("exec%-maven%-plugin") then
    return {
      root = dir,
      kind = "maven_exec",
      title = "Java (Maven exec)",
      uses_temp_dir = false,
      main_class = main_class,
      build = function()
        return "mvn -q compile"
      end,
      run = function(ctx)
        if ctx.extra_args ~= "" then
          return "mvn -q exec:java -Dexec.args=" .. vim.fn.shellescape(ctx.extra_args)
        end
        return "mvn -q exec:java"
      end,
    }
  end

  local has_runtime_deps = false
  for dep in pom:gmatch("<dependency>(.-)</dependency>") do
    local scope = dep:match("<scope>%s*([^<%s]+)%s*</scope>")
    if scope ~= "test" then
      has_runtime_deps = true
      break
    end
  end

  local candidates = main_class and { main_class }
    or find_java_main_candidates(dir .. "/src/main/java", source_file, false)

  if #candidates == 0 then
    return {
      root = dir,
      kind = "maven",
      title = "Java (Maven build)",
      uses_temp_dir = false,
      build = function()
        return "mvn -q compile"
      end,
      run = nil,
    }
  end

  return {
    root = dir,
    kind = "maven",
    title = "Java (Maven)",
    uses_temp_dir = has_runtime_deps,
    main_class = candidates[1],
    candidates = candidates,
    select_prompt = "Selecciona clase principal (Maven):",
    build = function(ctx)
      if has_runtime_deps then
        return "mvn -q compile dependency:build-classpath -Dmdep.outputFile="
          .. vim.fn.shellescape(ctx.temp_dir .. "/classpath.txt")
      end
      return "mvn -q compile"
    end,
    run = function(ctx)
      local chosen = ctx.selected or candidates[1]
      if has_runtime_deps then
        local cp_file = vim.fn.shellescape(ctx.temp_dir .. "/classpath.txt")
        local java_cmd = append_args('java -cp "$cp" ' .. vim.fn.shellescape(chosen), ctx.extra_args)
        return string.format(
          'cp_extra=$(cat %s 2>/dev/null); cp="target/classes${cp_extra:+:$cp_extra}"; %s',
          cp_file,
          java_cmd
        )
      end
      return append_args("java -cp target/classes " .. vim.fn.shellescape(chosen), ctx.extra_args)
    end,
  }
end

local function detect_gradle_project(dir)
  local gradlew = dir .. "/gradlew"
  local has_gradlew = vim.fn.filereadable(gradlew) == 1 and vim.fn.executable(gradlew) == 1
  local has_build_file = vim.fn.filereadable(dir .. "/build.gradle") == 1
    or vim.fn.filereadable(dir .. "/build.gradle.kts") == 1

  if not has_gradlew and not (has_build_file and vim.fn.executable("gradle") == 1) then
    return nil
  end

  local cmd = has_gradlew and "./gradlew" or "gradle"
  return {
    root = dir,
    kind = "gradle",
    title = "Java (Gradle)",
    uses_temp_dir = false,
    run = function(ctx)
      if ctx.extra_args ~= "" then
        return cmd .. " run --args=" .. vim.fn.shellescape(ctx.extra_args)
      end
      return cmd .. " run"
    end,
  }
end

local function detect_cargo_project(dir)
  if vim.fn.filereadable(dir .. "/Cargo.toml") ~= 1 or vim.fn.executable("cargo") ~= 1 then
    return nil
  end

  return {
    root = dir,
    kind = "cargo",
    title = "Rust (Cargo)",
    uses_temp_dir = false,
    build = function()
      return "cargo build"
    end,
    run = function(ctx)
      if ctx.extra_args ~= "" then
        return "cargo run -q -- " .. ctx.extra_args
      end
      return "cargo run -q"
    end,
  }
end

local function detect_cmake_project(dir)
  local cmake_path = dir .. "/CMakeLists.txt"
  if vim.fn.filereadable(cmake_path) ~= 1 or vim.fn.executable("cmake") ~= 1 then
    return nil
  end

  local text = read_file_text(cmake_path):gsub("#[^\r\n]*", "")
  local project_name = text:match("project%s*%(%s*([%w_%-%.]+)")
  local targets = {}
  local seen = {}

  for raw_target in text:gmatch("add_executable%s*%(%s*([%w_%-%.%${}]+)") do
    local target = raw_target
    if project_name then
      target = target:gsub("%${PROJECT_NAME}", project_name)
    end
    if target ~= "" and not target:find("[%${}]") and not seen[target] then
      seen[target] = true
      table.insert(targets, target)
    end
  end

  if #targets == 0 then
    return {
      root = dir,
      kind = "cmake",
      title = "C/C++ (CMake)",
      uses_temp_dir = false,
      build = function()
        return "cmake -S . -B build && cmake --build build"
      end,
      run = nil,
    }
  end

  return {
    root = dir,
    kind = "cmake",
    title = "C/C++ (CMake)",
    uses_temp_dir = false,
    candidates = targets,
    select_prompt = "Selecciona target ejecutable (CMake):",
    build = function(ctx)
      local target = ctx.selected or targets[1]
      return string.format("cmake -S . -B build && cmake --build build --target %s", vim.fn.shellescape(target))
    end,
    run = function(ctx)
      local target = ctx.selected or targets[1]
      local q_target = vim.fn.shellescape(target)
      local exec_line = append_args('"$bin"', ctx.extra_args)
      return string.format(
        'bin=$(find build -maxdepth 3 -type f -executable -name %s | head -n 1); '
          .. 'if [ -n "$bin" ]; then %s; else '
          .. 'printf "\\033[1;33m⚠ No se encontró ejecutable para target %s en build/\\033[0m\\n"; exit 1; fi',
        q_target,
        exec_line,
        target
      )
    end,
  }
end

local function detect_make_project(dir)
  if vim.fn.executable("make") ~= 1 then
    return nil
  end

  local makefile = nil
  for _, name in ipairs({ "Makefile", "makefile", "GNUmakefile" }) do
    local candidate = dir .. "/" .. name
    if vim.fn.filereadable(candidate) == 1 then
      makefile = candidate
      break
    end
  end
  if not makefile then
    return nil
  end

  local text = read_file_text(makefile)
  local has_run = text:match("^run%s*:") ~= nil or text:match("\nrun%s*:") ~= nil

  if has_run then
    return {
      root = dir,
      kind = "make",
      title = "Make (run)",
      uses_temp_dir = false,
      run = function(ctx)
        return append_args("make run", ctx.extra_args)
      end,
    }
  end

  return {
    root = dir,
    kind = "make",
    title = "Make (build)",
    uses_temp_dir = false,
    build = function()
      return "make"
    end,
    run = nil,
  }
end

local function has_python_main_guard(path)
  local text = read_file_text(path)
  return text:find("__name__%s*==%s*['\"]__main__['\"]") ~= nil
end

local function detect_python_project(dir, source_file, ft)
  local has_marker = vim.fn.filereadable(dir .. "/pyproject.toml") == 1
    or vim.fn.filereadable(dir .. "/requirements.txt") == 1
    or vim.fn.filereadable(dir .. "/setup.py") == 1
    or vim.fn.isdirectory(dir .. "/.venv") == 1
    or vim.fn.isdirectory(dir .. "/venv") == 1

  if not has_marker then
    return nil
  end

  local py_bin = nil
  local venv_env = vim.env.VIRTUAL_ENV
  if venv_env and venv_env ~= "" and vim.fn.executable(venv_env .. "/bin/python") == 1 then
    py_bin = venv_env .. "/bin/python"
  elseif vim.fn.executable(dir .. "/.venv/bin/python") == 1 then
    py_bin = dir .. "/.venv/bin/python"
  elseif vim.fn.executable(dir .. "/venv/bin/python") == 1 then
    py_bin = dir .. "/venv/bin/python"
  elseif vim.fn.executable("python3") == 1 then
    py_bin = "python3"
  end

  if not py_bin then
    return nil
  end

  local is_py_source = source_file ~= nil
    and is_subpath(source_file, dir)
    and (ft == "python" or source_file:sub(-3) == ".py")

  local entry = nil
  if is_py_source and has_python_main_guard(source_file) then
    entry = source_file
  elseif vim.fn.filereadable(dir .. "/main.py") == 1 then
    entry = dir .. "/main.py"
  elseif vim.fn.filereadable(dir .. "/app.py") == 1 then
    entry = dir .. "/app.py"
  elseif vim.fn.filereadable(dir .. "/__main__.py") == 1 then
    entry = dir .. "/__main__.py"
  elseif is_py_source then
    entry = source_file
  end

  if not entry then
    return nil
  end

  return {
    root = dir,
    kind = "python",
    title = "Python (Proyecto)",
    uses_temp_dir = false,
    python = py_bin,
    entry = entry,
    run = function(ctx)
      return append_args(vim.fn.shellescape(py_bin) .. " " .. vim.fn.shellescape(entry), ctx.extra_args)
    end,
  }
end

local function detect_node_project(dir)
  local pkg_path = dir .. "/package.json"
  if vim.fn.filereadable(pkg_path) ~= 1 then
    return nil
  end

  local ok, pkg = pcall(vim.json.decode, read_file_text(pkg_path))
  if not ok or type(pkg) ~= "table" then
    return nil
  end

  local scripts = type(pkg.scripts) == "table" and pkg.scripts or {}
  local has_npm = vim.fn.executable("npm") == 1

  if type(scripts.start) == "string" and has_npm then
    return {
      root = dir,
      kind = "node",
      title = "Node (Proyecto)",
      uses_temp_dir = false,
      run = function(ctx)
        if ctx.extra_args ~= "" then
          return "npm start -- " .. ctx.extra_args
        end
        return "npm start"
      end,
    }
  end

  if type(scripts.dev) == "string" and has_npm then
    return {
      root = dir,
      kind = "node",
      title = "Node (Proyecto)",
      uses_temp_dir = false,
      run = function(ctx)
        if ctx.extra_args ~= "" then
          return "npm run dev -- " .. ctx.extra_args
        end
        return "npm run dev"
      end,
    }
  end

  if type(pkg.main) == "string" and pkg.main ~= "" and vim.fn.executable("node") == 1 then
    return {
      root = dir,
      kind = "node",
      title = "Node (Proyecto)",
      uses_temp_dir = false,
      run = function(ctx)
        return append_args("node " .. vim.fn.shellescape(pkg.main), ctx.extra_args)
      end,
    }
  end

  return nil
end

local function detect_plain_java_project(dir, source_file, ft)
  if vim.fn.executable("javac") ~= 1 or vim.fn.executable("java") ~= 1 then
    return nil
  end

  local is_java = ft == "java" or (source_file ~= nil and source_file:sub(-5) == ".java")
  if not is_java then
    return nil
  end

  local src_root = nil
  local exclude_build_dirs = false

  if #find_java_files(dir .. "/src/main/java", false) > 0 then
    src_root = dir .. "/src/main/java"
  elseif #find_java_files(dir .. "/src", false) > 0 then
    src_root = dir .. "/src"
  elseif vim.fn.filereadable(dir .. "/.project") == 1 or vim.fn.isdirectory(dir .. "/.idea") == 1 then
    if #find_java_files(dir, true) > 0 then
      src_root = dir
      exclude_build_dirs = true
    end
  end

  if not src_root then
    return nil
  end

  local candidates = find_java_main_candidates(src_root, source_file, exclude_build_dirs)

  local resource_dir = nil
  if vim.fn.isdirectory(dir .. "/src/main/resources") == 1 then
    resource_dir = dir .. "/src/main/resources"
  elseif vim.fn.isdirectory(dir .. "/resources") == 1 then
    resource_dir = dir .. "/resources"
  end

  return {
    root = dir,
    kind = "java_plain",
    title = #candidates > 0 and "Java (Proyecto)" or "Java (Proyecto build)",
    uses_temp_dir = true,
    src_root = src_root,
    main_class = candidates[1],
    candidates = #candidates > 0 and candidates or nil,
    select_prompt = "Selecciona clase principal (Java):",
    build = function(ctx)
      local prune = ""
      if exclude_build_dirs then
        prune = " -not -path '*/.*' -not -path '*/target/*'"
          .. " -not -path '*/build/*' -not -path '*/bin/*' -not -path '*/out/*'"
      end
      return string.format(
        "find %s -type f -name '*.java'%s -print0 | xargs -0 javac -d %s",
        vim.fn.shellescape(src_root),
        prune,
        ctx.escaped_temp_dir
      )
    end,
    run = #candidates > 0 and function(ctx)
      local chosen = ctx.selected or candidates[1]
      local cp = resource_dir and (ctx.temp_dir .. ":" .. resource_dir) or ctx.temp_dir
      return append_args(
        string.format("java -cp %s %s", vim.fn.shellescape(cp), vim.fn.shellescape(chosen)),
        ctx.extra_args
      )
    end or nil,
  }
end

local function detect_project_in_dir(dir, source_file, ft)
  return detect_maven_project(dir, source_file)
    or detect_gradle_project(dir)
    or detect_cargo_project(dir)
    or detect_cmake_project(dir)
    or detect_make_project(dir)
    or detect_python_project(dir, source_file, ft)
    or detect_node_project(dir)
    or detect_plain_java_project(dir, source_file, ft)
end

local function has_git_marker(dir)
  return vim.fn.isdirectory(dir .. "/.git") == 1 or vim.fn.filereadable(dir .. "/.git") == 1
end

---Detecta un proyecto completo caminando hacia arriba desde `start_path`.
---@param start_path? string Ruta de archivo o directorio inicial.
---@param ft? string Filetype actual (opcional).
---@return table?
function M.detect_project(start_path, ft)
  local path = start_path
  if not path or path == "" then
    local buf_name = vim.api.nvim_buf_get_name(0)
    path = buf_name ~= "" and buf_name or vim.fn.getcwd()
  end

  local is_dir = vim.fn.isdirectory(path) == 1
  local start_dir = is_dir and normalize_dir(path) or normalize_dir(vim.fn.fnamemodify(path, ":p:h"))
  local source_file = (not is_dir and path ~= "") and vim.fn.fnamemodify(path, ":p") or nil
  local effective_ft = ft
  if not effective_ft or effective_ft == "" then
    effective_ft = source_file and vim.filetype.match({ filename = source_file }) or vim.bo.filetype
  end

  local home_raw = vim.env.HOME or ""
  local home = home_raw ~= "" and normalize_dir(home_raw) or ""

  local dir = start_dir
  while dir and dir ~= "" do
    if home ~= "" and dir == home and start_dir ~= home then
      break
    end

    local project = detect_project_in_dir(dir, source_file, effective_ft)
    if project then
      return project
    end

    if dir == "/" or has_git_marker(dir) then
      break
    end

    local parent = vim.fn.fnamemodify(dir, ":h")
    if parent == dir then
      break
    end
    dir = parent
  end

  return nil
end

local function save_project_buffers(project_root)
  local root = normalize_dir(project_root)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_loaded(buf)
      and vim.bo[buf].buftype == ""
      and vim.bo[buf].modifiable
      and vim.bo[buf].modified
    then
      local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":p")
      if name ~= "" and is_subpath(name, root) then
        vim.api.nvim_buf_call(buf, function()
          vim.cmd("silent! write")
        end)
      end
    end
  end
end

---Compila (si aplica) y ejecuta el archivo actual en una ventana flotante.
---@param opts? { with_args?: boolean }
function M.run(opts)
  opts = opts or {}

  local buf_name = vim.api.nvim_buf_get_name(0)
  if buf_name == "" then
    vim.notify("Guarda el archivo primero antes de ejecutarlo.", vim.log.levels.WARN, { title = "Code Runner" })
    return
  end

  local ft = vim.bo.filetype
  local runner = M.runners[ft]
  if not runner then
    vim.notify(
      string.format("No hay runner configurado para filetype '%s'. Agrégalo en M.runners (lua/util/runner.lua).", ft),
      vim.log.levels.WARN,
      { title = "Code Runner" }
    )
    return
  end

  local extra_args = ""
  if opts.with_args then
    local ok, input_args = pcall(vim.fn.input, "Argumentos de ejecución: ")
    if not ok then
      return
    end
    extra_args = vim.trim(input_args or "")
  end

  if vim.bo.modified then
    vim.cmd("silent! write")
  end

  local file = vim.fn.fnamemodify(buf_name, ":p")
  local dir = vim.fn.fnamemodify(file, ":h")
  local name = vim.fn.fnamemodify(file, ":t")
  local stem = vim.fn.fnamemodify(file, ":t:r")
  local ext = vim.fn.fnamemodify(file, ":e")
  local bin = runner.uses_temp_bin and (dir .. "/." .. stem .. ".out.tmp") or nil

  local ctx = {
    file = file,
    dir = dir,
    cwd = dir,
    name = name,
    label = name,
    stem = stem,
    ext = ext,
    bin = bin,
    escaped_file = vim.fn.shellescape(file),
    escaped_name = vim.fn.shellescape(name),
    escaped_label = vim.fn.shellescape(name),
    escaped_bin = bin and vim.fn.shellescape(bin) or nil,
    extra_args = extra_args,
  }

  launch_runner(runner, ctx)
end

---Detecta el proyecto desde el buffer/cwd actual y lo compila/ejecuta en una ventana flotante.
---@param opts? { with_args?: boolean }
function M.run_project(opts)
  opts = opts or {}

  local buf_name = vim.api.nvim_buf_get_name(0)
  local start_path = buf_name ~= "" and buf_name or vim.fn.getcwd()
  local project = M.detect_project(start_path, vim.bo.filetype)

  if not project then
    vim.notify(
      "No se detectó un proyecto desde este directorio. Usa <leader>cr para ejecutar un archivo suelto.",
      vim.log.levels.WARN,
      { title = "Code Runner" }
    )
    return
  end

  local function execute_with_selection(selected)
    local extra_args = ""
    if opts.with_args and project.run ~= nil then
      local ok, input_args = pcall(vim.fn.input, "Argumentos de ejecución: ")
      if not ok then
        return
      end
      extra_args = vim.trim(input_args or "")
    end

    save_project_buffers(project.root)

    local label = vim.fn.fnamemodify(project.root, ":t")
    if label == "" then
      label = project.root
    end

    local ctx = {
      file = buf_name ~= "" and vim.fn.fnamemodify(buf_name, ":p") or nil,
      project_root = project.root,
      dir = project.root,
      cwd = project.root,
      label = label,
      escaped_label = vim.fn.shellescape(label),
      extra_args = extra_args,
      selected = selected,
    }

    launch_runner(project, ctx)
  end

  local candidates = project.candidates
  if candidates and #candidates > 1 then
    vim.ui.select(
      candidates,
      { prompt = project.select_prompt or "Selecciona target / clase principal:" },
      function(choice)
        if not choice then
          return
        end
        execute_with_selection(choice)
      end
    )
    return
  end

  execute_with_selection(candidates and candidates[1] or nil)
end

local function apply_runner_lsp_keymaps(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if not M.runners[vim.bo[buf].filetype] then
    return
  end

  vim.keymap.set("n", "<leader>cr", function()
    M.run()
  end, { buffer = buf, desc = "Compilar y ejecutar código (Flotante)" })

  for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    if client:supports_method("textDocument/rename") then
      vim.keymap.set("n", "<leader>cN", vim.lsp.buf.rename, { buffer = buf, desc = "Rename (LSP)" })
      break
    end
  end
end

local function register_snacks_runner_keymaps()
  local ok, snacks = pcall(require, "snacks")
  if not ok or not snacks.keymap then
    return false
  end

  local function has_runner(buf)
    return buf ~= nil and vim.api.nvim_buf_is_valid(buf) and M.runners[vim.bo[buf].filetype] ~= nil
  end

  snacks.keymap.set("n", "<leader>cr", function()
    M.run()
  end, {
    lsp = {},
    enabled = has_runner,
    desc = "Compilar y ejecutar código (Flotante)",
  })

  snacks.keymap.set("n", "<leader>cN", vim.lsp.buf.rename, {
    lsp = { method = "textDocument/rename" },
    enabled = has_runner,
    desc = "Rename (LSP)",
  })

  return true
end

---Mantiene <leader>cr como ejecutor en buffers con runner configurado cuando se adjunta un LSP
---y deja el renombrado LSP disponible en <leader>cN (respetando <leader>cn de Neogen).
function M.setup_lsp_keymaps()
  register_snacks_runner_keymaps()

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("user_code_runner_lsp", { clear = true }),
    callback = function(args)
      if not register_snacks_runner_keymaps() then
        vim.schedule(function()
          apply_runner_lsp_keymaps(args.buf)
        end)
      end
    end,
  })
end

return M
