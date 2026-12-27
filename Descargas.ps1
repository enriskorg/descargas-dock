# Descargas: panel de descargas recientes al estilo de las pilas del Dock de Mac.
# Solo usa componentes incluidos en Windows (PowerShell y WPF).
#
#   Clic derecho > Ejecutar con PowerShell : instala y crea el acceso directo.
#   Parámetro -Mostrar                     : abre el panel (lo usa el acceso directo).

param([switch]$Mostrar)

# ---------- Ajustes ----------
$MaxArchivos = 10     # cuántos elementos mostrar
$Columnas    = 5      # elementos por fila
$TamIcono    = 72     # tamaño de las miniaturas
# -----------------------------

$Destino = Join-Path $env:LOCALAPPDATA 'DescargasDock'
$Script  = Join-Path $Destino 'Descargas.ps1'
$Dll     = Join-Path $Destino 'DescargasDock.dll'
$Marca   = Join-Path $Destino 'ultimo-cierre.txt'

$Codigo = @'
using System;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace DescargasDock
{
    [StructLayout(LayoutKind.Sequential)]
    public struct Tam { public int cx; public int cy; }

    [StructLayout(LayoutKind.Sequential)]
    public struct Margenes { public int izq; public int der; public int sup; public int inf; }

    [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"),
     InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IShellItemImageFactory
    {
        [PreserveSig] int GetImage(Tam size, int flags, out IntPtr hbm);
    }

    public static class Nativo
    {
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
        static extern void SHCreateItemFromParsingName(string path, IntPtr pbc,
            [MarshalAs(UnmanagedType.LPStruct)] Guid riid,
            [MarshalAs(UnmanagedType.Interface)] out IShellItemImageFactory item);
        [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr h);
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int v, int size);
        [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref Margenes m);
        [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
        [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool unir);
        [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
        [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);

        public static void Nitidez() { SetProcessDPIAware(); }

        public static bool BotonPulsado()
        {
            return (GetAsyncKeyState(1) & 0x8000) != 0 || (GetAsyncKeyState(2) & 0x8000) != 0;
        }

        public static void AlFrente(IntPtr h)
        {
            uint yo = GetCurrentThreadId();
            uint otro = GetWindowThreadProcessId(GetForegroundWindow(), IntPtr.Zero);
            bool unido = otro != 0 && otro != yo && AttachThreadInput(yo, otro, true);
            SetForegroundWindow(h);
            if (unido) AttachThreadInput(yo, otro, false);
        }

        // Esquinas redondeadas, tema y, si procede, fondo acrílico de Windows 11.
        public static void Estilo(IntPtr h, bool oscuro, bool acrilico)
        {
            int v = oscuro ? 1 : 0;
            DwmSetWindowAttribute(h, 20, ref v, 4);
            v = 2;
            DwmSetWindowAttribute(h, 33, ref v, 4);
            if (!acrilico) return;
            HwndSource.FromHwnd(h).CompositionTarget.BackgroundColor = Colors.Transparent;
            Margenes m = new Margenes();
            m.izq = m.der = m.sup = m.inf = -1;
            DwmExtendFrameIntoClientArea(h, ref m);
            v = 3;
            DwmSetWindowAttribute(h, 38, ref v, 4);
        }

        // Miniatura real del archivo, o su icono si soloIcono es verdadero.
        public static BitmapSource Imagen(string ruta, int px, bool soloIcono)
        {
            IntPtr hbm = IntPtr.Zero;
            try
            {
                IShellItemImageFactory f;
                SHCreateItemFromParsingName(ruta, IntPtr.Zero, typeof(IShellItemImageFactory).GUID, out f);
                Tam t = new Tam();
                t.cx = t.cy = px;
                if (f.GetImage(t, soloIcono ? 4 : 0, out hbm) != 0 || hbm == IntPtr.Zero) return null;
                BitmapSource b = Imaging.CreateBitmapSourceFromHBitmap(hbm, IntPtr.Zero,
                    Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
                if (b.Format.BitsPerPixel == 32)
                {
                    // Algunas miniaturas llegan con el canal alfa vacío y serían invisibles.
                    int paso = b.PixelWidth * 4;
                    byte[] datos = new byte[paso * b.PixelHeight];
                    b.CopyPixels(datos, paso, 0);
                    bool vacio = true;
                    for (int i = 3; i < datos.Length; i += 4)
                        if (datos[i] != 0) { vacio = false; break; }
                    if (vacio)
                        b = BitmapSource.Create(b.PixelWidth, b.PixelHeight, 96, 96,
                            PixelFormats.Bgr32, null, datos, paso);
                }
                b.Freeze();
                return b;
            }
            catch { return null; }
            finally { if (hbm != IntPtr.Zero) DeleteObject(hbm); }
        }
    }
}
'@

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml, System.Windows.Forms, System.Drawing
$Referencias = 'PresentationCore', 'WindowsBase', 'System.Xaml'

# ==================== Instalación ====================
if (-not $Mostrar) {
    try {
        $ErrorActionPreference = 'Stop'
        [void](New-Item -ItemType Directory -Path $Destino -Force)
        if ($PSCommandPath -ne $Script) { Copy-Item -LiteralPath $PSCommandPath -Destination $Script -Force }
        Unblock-File -LiteralPath $Script

        $icono = Join-Path $Destino 'Descargas.ico'
        [IO.File]::WriteAllBytes($icono, [Convert]::FromBase64String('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'))

        # Precompilar acelera la apertura. Si falla, el panel compila al vuelo.
        try {
            if (Test-Path -LiteralPath $Dll) { Remove-Item -LiteralPath $Dll -Force }
            Add-Type -TypeDefinition $Codigo -ReferencedAssemblies $Referencias -OutputAssembly $Dll
        } catch { }

        $shell = New-Object -ComObject WScript.Shell
        foreach ($carpeta in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
            $lnk = $shell.CreateShortcut((Join-Path $carpeta 'Descargas recientes.lnk'))
            $lnk.TargetPath = "$env:SystemRoot\System32\conhost.exe"
            $lnk.Arguments = "--headless `"$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe`" -NoProfile -STA -ExecutionPolicy Bypass -File `"$Script`" -Mostrar"
            $lnk.IconLocation = "$icono,0"
            $lnk.WorkingDirectory = $Destino
            $lnk.Description = 'Descargas recientes'
            $lnk.Save()
        }
        [void][System.Windows.MessageBox]::Show(
            "Listo. En el escritorio tienes el acceso directo «Descargas recientes».`n`nHaz clic derecho sobre él > Mostrar más opciones > Anclar a la barra de tareas.",
            'Descargas recientes')
    } catch {
        [void][System.Windows.MessageBox]::Show("No se pudo instalar:`n$($_.Exception.Message)", 'Descargas recientes')
    }
    return
}

# ==================== Panel ====================

# Pulsar el icono con el panel abierto lo cierra: no hay que volver a abrirlo.
if (Test-Path -LiteralPath $Marca) {
    try {
        $cierre = [long][IO.File]::ReadAllText($Marca)
        $inicio = [Diagnostics.Process]::GetCurrentProcess().StartTime.ToUniversalTime().Ticks
        if (($inicio - $cierre) -lt 8000000) {
            Remove-Item -LiteralPath $Marca -Force
            return
        }
    } catch { }
}

$cargado = $false
if (Test-Path -LiteralPath $Dll) {
    try { Add-Type -Path $Dll -ErrorAction Stop; $cargado = $true } catch { }
}
if (-not $cargado) { Add-Type -TypeDefinition $Codigo -ReferencedAssemblies $Referencias }

[DescargasDock.Nativo]::Nitidez()
$cursor   = [System.Windows.Forms.Cursor]::Position
$pantalla = [System.Windows.Forms.Screen]::FromPoint($cursor).WorkingArea
$g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
$escala = $g.DpiX / 96
$g.Dispose()

# Carpeta real de Descargas, aunque se haya movido a otro sitio.
$descargas = $null
try {
    $descargas = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}'
} catch { }
if (-not $descargas -or -not (Test-Path -LiteralPath $descargas)) { $descargas = Join-Path $env:USERPROFILE 'Downloads' }

function Get-Momento($f) {
    if ($f.CreationTime -gt $f.LastWriteTime) { $f.CreationTime } else { $f.LastWriteTime }
}
$archivos = @(Get-ChildItem -LiteralPath $descargas -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -notin '.crdownload', '.part', '.partial', '.tmp', '.download' } |
    Sort-Object { Get-Momento $_ } -Descending |
    Select-Object -First $MaxArchivos)

# Tema y transparencia, según la configuración de Windows.
$tema = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction SilentlyContinue
$oscuro = $tema.SystemUsesLightTheme -ne 1
$build = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').CurrentBuildNumber
$acrilico = ($build -ge 22621) -and ($tema.EnableTransparency -ne 0)

if ($oscuro) {
    $texto = '#FFFFFFFF'; $suave = '#B3FFFFFF'; $hover = '#22FFFFFF'; $pulsa = '#38FFFFFF'
    $fondo = if ($acrilico) { '#66202024' } else { '#FF2A2A2E' }
} else {
    $texto = '#FF1C1C1E'; $suave = '#99000000'; $hover = '#14000000'; $pulsa = '#26000000'
    $fondo = if ($acrilico) { '#80F6F6F8' } else { '#FFF6F6F8' }
}
$fondoVentana = if ($acrilico) { 'Transparent' } else { $fondo }

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Descargas recientes" WindowStyle="None" ResizeMode="NoResize"
        ShowInTaskbar="False" Topmost="True" SizeToContent="WidthAndHeight"
        WindowStartupLocation="Manual" Left="-10000" Top="-10000"
        Background="$fondoVentana" Foreground="$texto" UseLayoutRounding="True"
        FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="12">
  <Window.Resources>
    <Style x:Key="Celda" TargetType="Button">
      <Setter Property="Foreground" Value="$texto"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="B" CornerRadius="10" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="B" Property="Background" Value="$hover"/>
              </Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="B" Property="Background" Value="$hover"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="B" Property="Background" Value="$pulsa"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Border Background="$fondo">
    <StackPanel x:Name="Contenido" Margin="16,12,16,16" MinWidth="300">
      <StackPanel.RenderTransform><TranslateTransform Y="24"/></StackPanel.RenderTransform>
      <DockPanel Margin="8,0,0,8">
        <Button x:Name="AbrirCarpeta" DockPanel.Dock="Right" Style="{StaticResource Celda}"
                Foreground="$suave" Padding="10,5" Content="Abrir carpeta"/>
        <TextBlock Text="Descargas" FontSize="15" FontWeight="SemiBold" VerticalAlignment="Center"/>
      </DockPanel>
      <UniformGrid x:Name="Rejilla" HorizontalAlignment="Center"/>
      <TextBlock x:Name="Vacio" Text="No hay descargas" Foreground="$suave" Visibility="Collapsed"
                 HorizontalAlignment="Center" Margin="0,28,0,36"/>
    </StackPanel>
  </Border>
</Window>
"@

$win = [System.Windows.Markup.XamlReader]::Parse($xaml)
$contenido = $win.FindName('Contenido')
$rejilla = $win.FindName('Rejilla')
$estado = @{ Cerrando = $false; Arrastrando = $false; Menu = $false; Origen = $null; Soltado = $false }

function Close-Panel([switch]$PorClicFuera) {
    if ($estado.Cerrando) { return }
    $estado.Cerrando = $true
    if ($PorClicFuera) {
        try { [IO.File]::WriteAllText($Marca, [DateTime]::UtcNow.Ticks.ToString()) } catch { }
    }
    $win.Close()
}
function Show-EnCarpeta($ruta) {
    [void][Diagnostics.Process]::Start('explorer.exe', "/select,`"$ruta`"")
    Close-Panel
}
function Open-Elemento($ruta) {
    try {
        $psi = New-Object Diagnostics.ProcessStartInfo $ruta
        $psi.UseShellExecute = $true
        [void][Diagnostics.Process]::Start($psi)
        Close-Panel
    } catch { Show-EnCarpeta $ruta }
}
function New-ListaRutas($ruta) {
    $lista = New-Object System.Collections.Specialized.StringCollection
    [void]$lista.Add($ruta)
    , $lista
}
# Recorta por el centro, como Mac, para que se siga viendo la extensión.
function Get-NombreCorto($n) {
    if ($n.Length -le 30) { $n } else { $n.Substring(0, 17) + [char]0x2026 + $n.Substring($n.Length - 11) }
}
function Get-Tamano($f) {
    if ($f.PSIsContainer) { 'Carpeta' }
    elseif ($f.Length -ge 1MB) { '{0:N1} MB' -f ($f.Length / 1MB) }
    else { '{0:N0} KB' -f [Math]::Ceiling($f.Length / 1KB) }
}

$pendientes = New-Object System.Collections.Queue
$px = [int]($TamIcono * $escala)
$rejilla.Columns = [Math]::Max(1, [Math]::Min($Columnas, $archivos.Count))
if ($archivos.Count -eq 0) { $win.FindName('Vacio').Visibility = 'Visible' }

foreach ($f in $archivos) {
    $img = New-Object System.Windows.Controls.Image
    $img.Width = $TamIcono
    $img.Height = $TamIcono
    $img.Stretch = 'Uniform'
    [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($img, 'HighQuality')
    $sombra = New-Object System.Windows.Media.Effects.DropShadowEffect
    $sombra.BlurRadius = 8
    $sombra.ShadowDepth = 2
    $sombra.Direction = 270
    $sombra.Opacity = 0.3
    $img.Effect = $sombra
    $img.Source = [DescargasDock.Nativo]::Imagen($f.FullName, $px, $true)

    $nombre = New-Object System.Windows.Controls.TextBlock
    $nombre.Text = Get-NombreCorto $f.Name
    $nombre.TextWrapping = 'Wrap'
    $nombre.TextAlignment = 'Center'
    $nombre.Width = 104
    $nombre.Height = 34
    $nombre.Margin = '0,8,0,0'

    $pila = New-Object System.Windows.Controls.StackPanel
    [void]$pila.Children.Add($img)
    [void]$pila.Children.Add($nombre)

    $b = New-Object System.Windows.Controls.Button
    $b.Style = $win.FindResource('Celda')
    $b.Padding = '6,10,6,6'
    $b.Margin = '2'
    $b.Content = $pila
    $b.Tag = $f.FullName
    $b.ToolTip = "$($f.Name)`n$((Get-Momento $f).ToString('dd/MM/yyyy HH:mm'))  ·  $(Get-Tamano $f)"

    $b.Add_Click({ param($s, $e) Open-Elemento $s.Tag })
    $b.Add_PreviewMouseLeftButtonDown({ param($s, $e) $estado.Origen = $e.GetPosition($win) })
    $b.Add_PreviewMouseMove({
        param($s, $e)
        if ($e.LeftButton -ne 'Pressed' -or $estado.Arrastrando -or $null -eq $estado.Origen) { return }
        $p = $e.GetPosition($win)
        if ([Math]::Abs($p.X - $estado.Origen.X) -lt 5 -and [Math]::Abs($p.Y - $estado.Origen.Y) -lt 5) { return }
        $estado.Arrastrando = $true
        $estado.Origen = $null
        $efecto = 'None'
        try {
            $s.ReleaseMouseCapture()
            $datos = New-Object System.Windows.DataObject
            $datos.SetFileDropList((New-ListaRutas $s.Tag))
            $efecto = [System.Windows.DragDrop]::DoDragDrop($s, $datos, [System.Windows.DragDropEffects]::Copy)
        } finally { $estado.Arrastrando = $false }
        if ($efecto -ne 'None') { Close-Panel }
    })

    $menu = New-Object System.Windows.Controls.ContextMenu
    $opciones = @(
        @('Abrir', { param($s, $e) Open-Elemento $s.Tag }),
        @('Mostrar en la carpeta', { param($s, $e) Show-EnCarpeta $s.Tag }),
        @('Copiar', { param($s, $e) [System.Windows.Clipboard]::SetFileDropList((New-ListaRutas $s.Tag)); Close-Panel })
    )
    foreach ($o in $opciones) {
        $mi = New-Object System.Windows.Controls.MenuItem
        $mi.Header = $o[0]
        $mi.Tag = $f.FullName
        $mi.Add_Click($o[1])
        [void]$menu.Items.Add($mi)
    }
    $menu.Foreground = '#FF1C1C1E'
    $menu.Add_Opened({ $estado.Menu = $true })
    $menu.Add_Closed({ $estado.Menu = $false })
    $b.ContextMenu = $menu

    [void]$rejilla.Children.Add($b)
    $pendientes.Enqueue(@($img, $f.FullName))
}

$win.FindName('AbrirCarpeta').Add_Click({
    [void][Diagnostics.Process]::Start('explorer.exe', "`"$descargas`"")
    Close-Panel
})

# Primero salen los iconos; las miniaturas se cargan una a una con el panel ya visible.
$cargador = New-Object System.Windows.Threading.DispatcherTimer([System.Windows.Threading.DispatcherPriority]::Background)
$cargador.Interval = [TimeSpan]::FromMilliseconds(15)
$cargador.Add_Tick({
    if ($pendientes.Count -eq 0) { $cargador.Stop(); return }
    $par = $pendientes.Dequeue()
    $mini = [DescargasDock.Nativo]::Imagen($par[1], $px, $false)
    if ($null -ne $mini) { $par[0].Source = $mini }
})

# Respaldo para cerrar al hacer clic fuera si Windows no dio el foco al panel.
$vigia = New-Object System.Windows.Threading.DispatcherTimer
$vigia.Interval = [TimeSpan]::FromMilliseconds(60)
$vigia.Add_Tick({
    if ($estado.Cerrando -or $estado.Arrastrando -or $estado.Menu) { return }
    if (-not [DescargasDock.Nativo]::BotonPulsado()) { $estado.Soltado = $true; return }
    if (-not $estado.Soltado) { return }
    $c = [System.Windows.Forms.Cursor]::Position
    $p = $win.PointFromScreen((New-Object System.Windows.Point($c.X, $c.Y)))
    if ($p.X -lt 0 -or $p.Y -lt 0 -or $p.X -gt $win.ActualWidth -or $p.Y -gt $win.ActualHeight) {
        Close-Panel -PorClicFuera
    }
})

$win.Add_SourceInitialized({
    $h = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle
    [DescargasDock.Nativo]::Estilo($h, $oscuro, $acrilico)
})
$win.Add_Loaded({
    # Centrado sobre el icono pulsado y justo encima de la barra de tareas.
    $margen = 12
    $izq = $pantalla.Left / $escala + $margen
    $der = $pantalla.Right / $escala - $win.ActualWidth - $margen
    $win.Left = [Math]::Max($izq, [Math]::Min($der, $cursor.X / $escala - $win.ActualWidth / 2))
    $win.Top = $pantalla.Bottom / $escala - $win.ActualHeight - $margen

    $suavizado = New-Object System.Windows.Media.Animation.CubicEase
    $suavizado.EasingMode = 'EaseOut'
    $dur = New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds(220))
    $sube = New-Object System.Windows.Media.Animation.DoubleAnimation(24, 0, $dur)
    $sube.EasingFunction = $suavizado
    $aparece = New-Object System.Windows.Media.Animation.DoubleAnimation(0, 1, $dur)
    $contenido.RenderTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $sube)
    $contenido.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $aparece)
})
$win.Add_ContentRendered({
    $h = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle
    [DescargasDock.Nativo]::AlFrente($h)
    [void]$win.Activate()
    $cargador.Start()
    $vigia.Start()
})
$win.Add_Deactivated({
    if (-not $estado.Arrastrando -and -not $estado.Menu) { Close-Panel -PorClicFuera }
})
$win.Add_PreviewKeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { Close-Panel } })
$win.Add_Closing({ $estado.Cerrando = $true; $cargador.Stop(); $vigia.Stop() })

[void]$win.ShowDialog()
