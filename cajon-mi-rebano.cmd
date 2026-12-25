@echo off
title Impresora y cajon - Mi Rebano
set "YO=%~f0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:YO); $a=$t.IndexOf('#INSTALA'+'#'); $b=$t.LastIndexOf('#PROGRAMA'+'#'); Invoke-Expression $t.Substring($a,$b-$a)"
echo.
pause
exit /b
#INSTALA#
$ErrorActionPreference='Stop'
try {
  $d=Join-Path $env:LOCALAPPDATA 'CajonMiRebano'; New-Item -ItemType Directory -Force $d | Out-Null
  $f=Join-Path $d 'cajon.ps1'; $t=[IO.File]::ReadAllText($env:YO); $m='#PROGRAMA'+'#'
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*-File*cajon.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  [IO.File]::WriteAllText($f,$t.Substring($t.LastIndexOf($m)+$m.Length).TrimStart(),(New-Object Text.UTF8Encoding($true)))
  $a='-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "'+$f+'"'
  $l=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Startup')) 'Cajon Mi Rebano.lnk'))
  $l.TargetPath=(Get-Command powershell.exe).Source; $l.Arguments=$a; $l.WindowStyle=7; $l.Save()
  Start-Process powershell.exe -ArgumentList $a -WindowStyle Hidden
  Write-Host ''; Write-Host '  Listo. El programa de la impresora y el cajon quedo instalado y arranca solo con Windows.' -ForegroundColor Green
  Write-Host '  Vuelve al punto de venta: Configuracion, Impresora y cajon, Conectar.'
} catch { Write-Host ''; Write-Host ('  No se pudo instalar: '+$_.Exception.Message) -ForegroundColor Red }
#PROGRAMA#
# Impresora de tirillas y cajon monedero - Veterinaria Mi Rebano (version 2)
# Atiende solo en este computador (localhost) y solo al punto de venta. Imprime las tirillas y abre el cajon.
param([int]$Puerto = 17890)
$ErrorActionPreference = 'Stop'
$Origen = 'https://zamoraejairo-star.github.io'
if (-not ('MiRebano.Cajon' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace MiRebano {
  public static class Cajon {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DOC { public string Nombre; public string Salida; public string Tipo; }
    [DllImport("winspool.drv", EntryPoint = "OpenPrinterW", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool OpenPrinter(string n, out IntPtr h, IntPtr d);
    [DllImport("winspool.drv", SetLastError = true)] static extern bool ClosePrinter(IntPtr h);
    [DllImport("winspool.drv", EntryPoint = "StartDocPrinterW", CharSet = CharSet.Unicode, SetLastError = true)] static extern int StartDocPrinter(IntPtr h, int nivel, ref DOC d);
    [DllImport("winspool.drv", SetLastError = true)] static extern bool EndDocPrinter(IntPtr h);
    [DllImport("winspool.drv", SetLastError = true)] static extern bool StartPagePrinter(IntPtr h);
    [DllImport("winspool.drv", SetLastError = true)] static extern bool EndPagePrinter(IntPtr h);
    [DllImport("winspool.drv", SetLastError = true)] static extern bool WritePrinter(IntPtr h, byte[] b, int n, out int e);
    static Exception Falla(string paso) { return new Exception(paso + ". Codigo de Windows " + Marshal.GetLastWin32Error()); }
    public static void Abrir(string impresora) {
      // ESC p: pulso a las dos salidas posibles del cajon
      Enviar(impresora, "Abrir cajon", new byte[] { 0x1B, 0x70, 0x00, 0x19, 0xFA, 0x1B, 0x70, 0x01, 0x19, 0xFA });
    }
    public static void Enviar(string impresora, string nombre, byte[] b) {
      IntPtr h; int e;
      if (!OpenPrinter(impresora, out h, IntPtr.Zero)) throw Falla("No se pudo usar la impresora");
      try {
        DOC d = new DOC(); d.Nombre = nombre; d.Salida = null; d.Tipo = "RAW";
        if (StartDocPrinter(h, 1, ref d) == 0) throw Falla("La impresora no acepto la orden");
        try {
          if (!StartPagePrinter(h)) throw Falla("La impresora no acepto la orden");
          if (!WritePrinter(h, b, b.Length, out e) || e != b.Length) throw Falla("No se pudo enviar la orden");
          EndPagePrinter(h);
        } finally { EndDocPrinter(h); }
      } finally { ClosePrinter(h); }
    }
  }
}
'@
}
if (-not (Get-Command Ver-Impresoras -ErrorAction SilentlyContinue)) {
  function Ver-Impresoras { @(Get-CimInstance Win32_Printer | ForEach-Object { @{ nombre = [string]$_.Name; principal = [bool]$_.Default } }) }
  function Abrir-Cajon($n) { [MiRebano.Cajon]::Abrir($n) }
  function Imprimir-Tirilla($n, $b) { [MiRebano.Cajon]::Enviar($n, 'Tirilla Mi Rebano', $b) }
}
$s = New-Object System.Net.HttpListener
$s.Prefixes.Add("http://localhost:$Puerto/")
try { $s.Start() } catch { exit 1 }
while ($s.IsListening) {
  $c = $s.GetContext(); $q = $c.Request; $r = $c.Response
  try {
    $cod = 200; $o = @{ ok = $true }
    if ($q.Headers['Origin'] -ne $Origen) { $cod = 403; $o = @{ error = 'Origen no permitido' } }
    else {
      $r.Headers.Add('Access-Control-Allow-Origin', $Origen)
      $r.Headers.Add('Access-Control-Allow-Headers', 'content-type')
      $r.Headers.Add('Access-Control-Allow-Private-Network', 'true')
      if ($q.HttpMethod -eq 'OPTIONS') { }
      elseif ($q.HttpMethod -eq 'POST' -and $q.Url.AbsolutePath -eq '/impresoras') { $o.version = 2; $o.impresoras = @(Ver-Impresoras) }
      elseif ($q.HttpMethod -eq 'POST' -and @('/abrir', '/imprimir') -contains $q.Url.AbsolutePath) {
        $l = New-Object System.IO.StreamReader($q.InputStream, [Text.Encoding]::UTF8)
        $j = $l.ReadToEnd() | ConvertFrom-Json; $n = [string]$j.impresora
        if (@(Ver-Impresoras | ForEach-Object { $_.nombre }) -notcontains $n) { $cod = 404; $o = @{ error = 'No se encuentra la impresora ' + $n } }
        elseif ($q.Url.AbsolutePath -eq '/abrir') { Abrir-Cajon $n }
        else {
          $d = [Convert]::FromBase64String([string]$j.datos)
          if ($d.Length -lt 8 -or $d.Length -gt 2000000) { $cod = 400; $o = @{ error = 'La tirilla llego incompleta' } } else { Imprimir-Tirilla $n $d }
        }
      }
      else { $cod = 404; $o = @{ error = 'No existe' } }
    }
  } catch { $cod = 500; $o = @{ error = [string]$_.Exception.Message } }
  try {
    $b = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $o -Depth 4 -Compress))
    $r.StatusCode = $cod; $r.ContentType = 'application/json; charset=utf-8'; $r.ContentLength64 = $b.Length
    $r.OutputStream.Write($b, 0, $b.Length); $r.Close()
  } catch { }
}
