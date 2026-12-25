# Janela principal do Orbis
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)

$ErrorActionPreference = 'Stop'
$PastaScripts = $PSScriptRoot
$PastaKit     = Split-Path -Parent $PastaScripts

# Modo teste: so liga se existir "modo-teste.txt" na pasta do Orbis. Anota o que foi usado
# (sem nada pessoal) na pasta RESULTADOS-DO-TESTE, ao lado da pasta do Orbis.
$script:modoTeste = Test-Path (Join-Path $PastaKit 'modo-teste.txt')
if ($script:modoTeste) {
    $script:pastaTeste = Join-Path (Split-Path -Parent $PastaKit) 'RESULTADOS-DO-TESTE'
    try { New-Item -ItemType Directory -Force -Path $script:pastaTeste | Out-Null } catch { }
    $script:arqTeste = Join-Path $script:pastaTeste ('uso-' + (Get-Date -Format 'yyyy-MM-dd_HH-mm') + '.txt')
}
$script:tst = @{ Ok = 0; Falha = 0; Erro = 0; Cliques = 0 }
$script:errosVistos = New-Object System.Collections.Generic.HashSet[string]
function Log-Erro([string]$onde, $erros) {
    if (-not $script:modoTeste) { return }
    foreach ($e in @($erros)) {
        if (-not $e) { continue }
        $m = [string]$e; if ($e.InvocationInfo) { $m += ' (linha ' + $e.InvocationInfo.ScriptLineNumber + ')' }
        if ($script:errosVistos.Add($onde + $m)) { $script:tst.Erro++; Log-Teste ('   [ERRO] ' + $onde + ': ' + $m) }
    }
}
function Log-Teste([string]$texto) {
    if (-not $script:modoTeste) { return }
    $texto = $texto -replace ('(?i)\\Users\\' + [regex]::Escape($env:USERNAME)), '\Users\<usuario>'
    try { Add-Content -Path $script:arqTeste -Value ((Get-Date -Format 'HH:mm:ss') + '  ' + $texto) -Encoding UTF8 } catch { }
}$PastaBackup  = Join-Path $PastaKit 'backup'
$ArqModoHub   = Join-Path $PastaBackup 'hub-modo.txt'
$ArqOpcoes    = Join-Path $PastaBackup 'preparar.json'
$ArqIcone     = Join-Path $PastaKit 'app\otimizador.ico'
$ArqNativo    = Join-Path $PastaKit 'app\Nativo.dll'

# letras nitidas: avisa o Windows que o hub desenha na resolucao real
try {
    if (-not ('OtimizadorNativo' -as [type])) {
        if (-not (Test-Path $ArqNativo)) {
            Add-Type -OutputAssembly $ArqNativo -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class OtimizadorNativo {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s);
}
'@
        }
        Add-Type -Path $ArqNativo
    }
    [void][OtimizadorNativo]::SetProcessDPIAware()
} catch { }
# barra de tarefas: o hub aparece como "Otimizador", nao como PowerShell
try {
    $ArqNativo2 = Join-Path $PastaKit 'app\Nativo2.dll'
    if (-not ('OtimizadorApp' -as [type])) {
        if (-not (Test-Path $ArqNativo2)) {
            Add-Type -OutputAssembly $ArqNativo2 -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class OtimizadorApp {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
}
'@
        }
        Add-Type -Path $ArqNativo2
    }
    [void][OtimizadorApp]::SetCurrentProcessExplicitAppUserModelID('Otimizador.Hub')
} catch { }

. (Join-Path $PastaScripts 'listas.ps1')

# uma janela so: se ja estiver aberto, so traz para frente
$mutex = New-Object System.Threading.Mutex($false, 'Local\OtimizadorGamerHub')
$temMutex = $false
try { $temMutex = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $temMutex = $true }
if (-not $temMutex) {
    try { Add-Type -AssemblyName Microsoft.VisualBasic; [Microsoft.VisualBasic.Interaction]::AppActivate('Orbis') } catch { }
    return
}

# icones: [[ic GLIFO cor tamanho]] vira um quadradinho colorido com o desenho
$CoresIcone = @{
    orange = @('#FFB340', '#FF8A00'); green = @('#4CD964', '#28B446'); purple = @('#C77DFF', '#9B51E0')
    red = @('#FF7A70', '#FF3B30'); blue = @('#5AA9FF', '#0A6CFF'); indigo = @('#8E8CFF', '#5E5CE6')
    teal = @('#64D2FF', '#2BA8E0'); gray = @('#B4B4BA', '#8E8E93'); pink = @('#FF7A93', '#FF2D55')
}
function Expand-Icones([string]$x) {
    [regex]::Replace($x, '\[\[ic (\w{4}) (\w+) (\d+)\]\]', [Text.RegularExpressions.MatchEvaluator]{
        param($m)
        $g = $m.Groups[1].Value; $c = $CoresIcone[$m.Groups[2].Value]; $s = [int]$m.Groups[3].Value
        $r = [Math]::Round($s * 0.3); $f = [Math]::Round($s * 0.5)
        "<Border Width=`"$s`" Height=`"$s`" CornerRadius=`"$r`" VerticalAlignment=`"Center`"><Border.Background><LinearGradientBrush StartPoint=`"0,0`" EndPoint=`"0,1`"><GradientStop Color=`"$($c[0])`" Offset=`"0`"/><GradientStop Color=`"$($c[1])`" Offset=`"1`"/></LinearGradientBrush></Border.Background><TextBlock Text=`"&#x$g;`" FontFamily=`"Segoe Fluent Icons, Segoe MDL2 Assets`" FontSize=`"$f`" Foreground=`"White`" HorizontalAlignment=`"Center`" VerticalAlignment=`"Center`"/></Border>"
    })
}

try {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing
    # animacoes na taxa da tela
    $hzTela = 60; try { $hzTela = [int](@(Get-CimInstance Win32_VideoController | Where-Object { $_.CurrentRefreshRate -gt 0 } | Measure-Object CurrentRefreshRate -Maximum).Maximum) } catch { }
    if ($hzTela -lt 60) { $hzTela = 60 } elseif ($hzTela -gt 240) { $hzTela = 240 }
    $pcSemAceleracao = ([Windows.Media.RenderCapability]::Tier -shr 16) -eq 0
    try { [Windows.Media.Animation.Timeline]::DesiredFrameRateProperty.OverrideMetadata([Windows.Media.Animation.Timeline], (New-Object Windows.FrameworkPropertyMetadata ([object][int]$hzTela))) } catch { }
    # "subir 2" no hover em pixels inteiros
    $escalaTela = 1.0; try { $gx = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $escalaTela = $gx.DpiY / 96; $gx.Dispose() } catch { }
    $subirHover = - [Math]::Max(1, [Math]::Round(2 * $escalaTela)) / $escalaTela

    $xamlTxt = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Orbis" Width="740" SizeToContent="Height" WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" ResizeMode="CanMinimize"
        UseLayoutRounding="True" SnapsToDevicePixels="True"
        TextOptions.TextFormattingMode="Ideal" TextOptions.TextRenderingMode="ClearType" TextOptions.TextHintingMode="Fixed" RenderOptions.ClearTypeHint="Enabled">
  <Window.Background>
    <LinearGradientBrush StartPoint="0,0" EndPoint="0,340" MappingMode="Absolute">
      <GradientStop Color="#EDF1FF" Offset="0"/>
      <GradientStop Color="#F5F5F7" Offset="1"/>
    </LinearGradientBrush>
  </Window.Background>
  <Window.Resources>
    <FontFamily x:Key="Icones">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <SolidColorBrush x:Key="Cinza" Color="#6E6E73"/>
    <SolidColorBrush x:Key="Linha" Color="#EEEEF2"/>
    <SolidColorBrush x:Key="Trilho" Color="#EDEDF2"/>
    <LinearGradientBrush x:Key="DestaqueTrab" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#16B9D4" Offset="0"/>
      <GradientStop Color="#1C6DF2" Offset="1"/>
    </LinearGradientBrush>
    <LinearGradientBrush x:Key="Destaque" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#3D8BFF" Offset="0"/>
      <GradientStop Color="#1450D8" Offset="1"/>
    </LinearGradientBrush>
    <RadialGradientBrush x:Key="Brilho" GradientOrigin="0.5,0.5" Center="0.5,0.5" RadiusX="0.5" RadiusY="0.5">
      <GradientStop Color="#552878FF" Offset="0"/>
      <GradientStop Color="#002878FF" Offset="1"/>
    </RadialGradientBrush>

    <!-- Cartao: a sombra fica numa camada SEPARADA do texto (texto nitido) -->
    <Style x:Key="Card" TargetType="ContentControl">
      <Setter Property="Padding" Value="16,13"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ContentControl">
            <Grid>
              <Border Background="#FFFFFF" CornerRadius="18">
                <Border.Effect><DropShadowEffect BlurRadius="22" ShadowDepth="3" Direction="270" Opacity="0.07" Color="#1B1F3B"/></Border.Effect>
              </Border>
              <Border x:Name="realce" CornerRadius="18" BorderThickness="1.2" BorderBrush="#992878FF" Background="#0A2878FF" Opacity="0"/>
              <Border Padding="{TemplateBinding Padding}"><ContentPresenter/></Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="realce" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.18"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="realce" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.25"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Rotulo" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{StaticResource Cinza}"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Margin" Value="8,0,0,0"/>
    </Style>
    <Style x:Key="Valor" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#1D1D1F"/>
      <Setter Property="FontSize" Value="19"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,10,0,0"/>
    </Style>
    <Style x:Key="Secao" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#1D1D1F"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="4,18,0,9"/>
    </Style>
    <Style x:Key="Sub" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{StaticResource Cinza}"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
    </Style>
    <Style x:Key="Item" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#1D1D1F"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
    </Style>
    <Style x:Key="Grupo" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{StaticResource Cinza}"/>
      <Setter Property="FontSize" Value="11.5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,2,0,6"/>
    </Style>
    <Style x:Key="Titulo" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#1D1D1F"/>
      <Setter Property="FontSize" Value="27"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Margin" Value="0,4,0,14"/>
    </Style>

    <!-- Botao-cartao: sombra cresce no mouse, sobe 2px e "afunda" no clique -->
    <Style x:Key="Planeta" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="RenderTransformOrigin" Value="0.5,0.32"/>
      <Setter Property="RenderTransform"><Setter.Value><ScaleTransform/></Setter.Value></Setter>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Grid Background="Transparent"><ContentPresenter/></Grid></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="BtnCard" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#1D1D1F"/>
      <Setter Property="Background" Value="#FFFFFF"/>
      <Setter Property="BorderBrush" Value="#0071E3"/>
      <Setter Property="Padding" Value="14,11"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="HorizontalContentAlignment" Value="Left"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid x:Name="root" RenderTransformOrigin="0.5,0.5">
              <Grid.RenderTransform><TransformGroup><ScaleTransform ScaleX="1" ScaleY="1"/><TranslateTransform Y="0"/></TransformGroup></Grid.RenderTransform>
              <Border x:Name="sh" Background="{TemplateBinding Background}" CornerRadius="16">
                <Border.Effect><DropShadowEffect BlurRadius="18" ShadowDepth="3" Direction="270" Opacity="0.07" Color="#1B1F3B"/></Border.Effect>
              </Border>
              <Border x:Name="hl" Background="{TemplateBinding BorderBrush}" CornerRadius="16" Opacity="0"/>
              <Border Padding="{TemplateBinding Padding}">
                <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
              </Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sh" Storyboard.TargetProperty="(Border.Effect).(DropShadowEffect.Opacity)" To="0.16" Duration="0:0:0.2"/>
                  <DoubleAnimation Storyboard.TargetName="sh" Storyboard.TargetProperty="(Border.Effect).(DropShadowEffect.BlurRadius)" To="28" Duration="0:0:0.2"/>
                  <DoubleAnimation Storyboard.TargetName="hl" Storyboard.TargetProperty="Opacity" To="0.06" Duration="0:0:0.2"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[1].(TranslateTransform.Y)" To="SUBIRHOVER" Duration="0:0:0.2"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="sh" Storyboard.TargetProperty="(Border.Effect).(DropShadowEffect.Opacity)" Duration="0:0:0.3"/>
                  <DoubleAnimation Storyboard.TargetName="sh" Storyboard.TargetProperty="(Border.Effect).(DropShadowEffect.BlurRadius)" Duration="0:0:0.3"/>
                  <DoubleAnimation Storyboard.TargetName="hl" Storyboard.TargetProperty="Opacity" Duration="0:0:0.3"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[1].(TranslateTransform.Y)" Duration="0:0:0.3"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleX)" To="0.97" Duration="0:0:0.08"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleY)" To="0.97" Duration="0:0:0.08"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleX)" Duration="0:0:0.22"/>
                  <DoubleAnimation Storyboard.TargetName="root" Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleY)" Duration="0:0:0.22"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Segmento: a "pilula" branca desliza por tras -->
    <Style x:Key="Seg" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#1D1D1F"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Padding" Value="10,7"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="b" Storyboard.TargetProperty="Opacity" To="0.65" Duration="0:0:0.15"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="b" Storyboard.TargetProperty="Opacity" Duration="0:0:0.25"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Pilula" TargetType="Border">
      <Setter Property="Background" Value="#FFFFFE"/>
      <Setter Property="HorizontalAlignment" Value="Left"/>
      <Setter Property="Opacity" Value="0"/>
      <Setter Property="Effect"><Setter.Value><DropShadowEffect BlurRadius="10" ShadowDepth="1" Direction="270" Opacity="0.14" Color="#1B1F3B"/></Setter.Value></Setter>
    </Style>

    <!-- Alavanca (interruptor estilo iPhone) -->
    <Style x:Key="Alavanca" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Width="46" Height="28" Background="Transparent">
              <Border CornerRadius="14" Background="#E3E3E8"/>
              <Border x:Name="on" CornerRadius="14" Opacity="0">
                <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#3DDC68" Offset="0"/><GradientStop Color="#2DBE55" Offset="1"/></LinearGradientBrush></Border.Background>
              </Border>
              <Ellipse x:Name="knob" Width="24" Height="24" Fill="White" HorizontalAlignment="Left" Margin="2,0,0,0">
                <Ellipse.Effect><DropShadowEffect BlurRadius="5" ShadowDepth="1" Direction="270" Opacity="0.25"/></Ellipse.Effect>
                <Ellipse.RenderTransform><TranslateTransform X="0"/></Ellipse.RenderTransform>
              </Ellipse>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="knob" Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.X)" To="18" Duration="0:0:0.24">
                    <DoubleAnimation.EasingFunction><BackEase EasingMode="EaseOut" Amplitude="0.35"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                  <DoubleAnimation Storyboard.TargetName="on" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.22"/>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="knob" Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.X)" To="0" Duration="0:0:0.24">
                    <DoubleAnimation.EasingFunction><BackEase EasingMode="EaseOut" Amplitude="0.35"/></DoubleAnimation.EasingFunction></DoubleAnimation>
                  <DoubleAnimation Storyboard.TargetName="on" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.22"/>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Barra de rolagem fina e arredondada -->
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="10"/>
      <Setter Property="MinWidth" Value="10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb"><Border CornerRadius="3" Background="#C7C7CC" Margin="2,4"/></ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <ScrollViewer VerticalScrollBarVisibility="Auto" Focusable="False">
  <Grid Margin="28,18,28,20">

    <!-- ======================= ENTRADA ======================= -->
    <Grid x:Name="pgEntrada" MinHeight="600">
      <!-- tema: so o icone, no canto -->
      <Button x:Name="btTemaE" Style="{StaticResource Seg}" Padding="0" HorizontalAlignment="Right" VerticalAlignment="Top" Panel.ZIndex="5" ToolTip="Claro / escuro">
          <Border Width="70" Height="36" CornerRadius="18" Background="#E6E8F0" Padding="4">
            <Grid>
              <TextBlock Text="&#xE706;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="7,0,0,0"/>
              <TextBlock Text="&#xE708;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,7,0"/>
              <Border x:Name="knTemaE" Width="28" Height="28" CornerRadius="14" Background="#FFFFFE" HorizontalAlignment="Left">
                <Border.Effect><DropShadowEffect BlurRadius="8" ShadowDepth="1" Direction="270" Opacity="0.3" Color="#000000"/></Border.Effect>
                <Border.RenderTransform><TranslateTransform/></Border.RenderTransform>
                <TextBlock x:Name="icTemaE" Text="&#xE706;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#FF9F0A" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
            </Grid>
          </Border>
        </Button>

      
      <StackPanel x:Name="enEscolha" VerticalAlignment="Center">
        <TextBlock Text="O que você vai fazer agora?" FontSize="30" FontWeight="SemiBold" Foreground="#1D1D1F" HorizontalAlignment="Center" Margin="0,4,0,22"/>
        <Canvas x:Name="enPalco" Width="660" Height="336">
          <Ellipse Width="430" Height="300" Canvas.Left="115" Canvas.Top="-62" Fill="{StaticResource Brilho}" IsHitTestVisible="False"/>
          <Ellipse Width="530" Height="184" Canvas.Left="65" Canvas.Top="13" Stroke="#2878FF" StrokeThickness="1.5" Opacity="0.4" IsHitTestVisible="False"/>
          <Image x:Name="imgLogoP" Width="132" Height="132" Canvas.Left="264" Canvas.Top="0" RenderOptions.BitmapScalingMode="HighQuality" RenderTransformOrigin="0.5,0.5"><Image.RenderTransform><ScaleTransform/></Image.RenderTransform></Image>
          <Ellipse x:Name="enAnel" Width="112" Height="112" Canvas.Left="-56" Canvas.Top="-56" Stroke="#2878FF" StrokeThickness="2.5" Opacity="0" IsHitTestVisible="False"><Ellipse.RenderTransform><TranslateTransform/></Ellipse.RenderTransform></Ellipse>
          <Button x:Name="esTrabalho" Style="{StaticResource Planeta}" Canvas.Left="30" Canvas.Top="113" Width="170">
            <StackPanel>
              <Grid Width="92" Height="92">
                <Ellipse><Ellipse.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#27CFE4" Offset="0"/><GradientStop Color="#0C7FA8" Offset="1"/></LinearGradientBrush></Ellipse.Fill></Ellipse>
                <Ellipse><Ellipse.Fill><RadialGradientBrush GradientOrigin="0.3,0.25" Center="0.42,0.4" RadiusX="0.66" RadiusY="0.66"><GradientStop Color="#66FFFFFF" Offset="0"/><GradientStop Color="#00FFFFFF" Offset="0.42"/><GradientStop Color="#8C000A26" Offset="1"/></RadialGradientBrush></Ellipse.Fill></Ellipse>
                <TextBlock Text="&#xE821;" FontFamily="{StaticResource Icones}" FontSize="33" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Grid>
              <TextBlock Text="Trabalho" FontSize="20" FontWeight="SemiBold" Foreground="#1D1D1F" HorizontalAlignment="Center" Margin="0,14,0,0"/>
              <TextBlock Text="documentos, internet, estudo" FontSize="12.5" Foreground="{StaticResource Cinza}" HorizontalAlignment="Center" Margin="0,2,0,0"/>
            </StackPanel>
          </Button>
          <Button x:Name="esAmbos" Style="{StaticResource Planeta}" Canvas.Left="245" Canvas.Top="151" Width="170">
            <StackPanel>
              <Grid Width="92" Height="92">
                <Ellipse><Ellipse.Fill><LinearGradientBrush StartPoint="0.1,0" EndPoint="0.9,1"><GradientStop Color="#1FB9D2" Offset="0"/><GradientStop Color="#1FB9D2" Offset="0.495"/><GradientStop Color="#2878FF" Offset="0.505"/><GradientStop Color="#2878FF" Offset="1"/></LinearGradientBrush></Ellipse.Fill></Ellipse>
                <Ellipse><Ellipse.Fill><RadialGradientBrush GradientOrigin="0.3,0.25" Center="0.42,0.4" RadiusX="0.66" RadiusY="0.66"><GradientStop Color="#66FFFFFF" Offset="0"/><GradientStop Color="#00FFFFFF" Offset="0.42"/><GradientStop Color="#8C000A26" Offset="1"/></RadialGradientBrush></Ellipse.Fill></Ellipse>
                <TextBlock Text="&#xE8AB;" FontFamily="{StaticResource Icones}" FontSize="33" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Grid>
              <TextBlock Text="Os dois" FontSize="20" FontWeight="SemiBold" Foreground="#1D1D1F" HorizontalAlignment="Center" Margin="0,14,0,0"/>
              <TextBlock Text="trabalha e joga no mesmo PC" FontSize="12.5" Foreground="{StaticResource Cinza}" HorizontalAlignment="Center" Margin="0,2,0,0"/>
            </StackPanel>
          </Button>
          <Button x:Name="esJogos" Style="{StaticResource Planeta}" Canvas.Left="460" Canvas.Top="113" Width="170">
            <StackPanel>
              <Grid Width="92" Height="92">
                <Ellipse><Ellipse.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#4C95FF" Offset="0"/><GradientStop Color="#1450D8" Offset="1"/></LinearGradientBrush></Ellipse.Fill></Ellipse>
                <Ellipse><Ellipse.Fill><RadialGradientBrush GradientOrigin="0.3,0.25" Center="0.42,0.4" RadiusX="0.66" RadiusY="0.66"><GradientStop Color="#66FFFFFF" Offset="0"/><GradientStop Color="#00FFFFFF" Offset="0.42"/><GradientStop Color="#8C000A26" Offset="1"/></RadialGradientBrush></Ellipse.Fill></Ellipse>
                <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Icones}" FontSize="33" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Grid>
              <TextBlock Text="Jogos" FontSize="20" FontWeight="SemiBold" Foreground="#1D1D1F" HorizontalAlignment="Center" Margin="0,14,0,0"/>
              <TextBlock Text="mais FPS, menos travadas" FontSize="12.5" Foreground="{StaticResource Cinza}" HorizontalAlignment="Center" Margin="0,2,0,0"/>
            </StackPanel>
          </Button>
        </Canvas>
        <TextBlock x:Name="stEnDesc" FontSize="14" Foreground="{StaticResource Cinza}" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" Width="520" Height="42" LineHeight="21" Margin="0,18,0,0"/>
        <StackPanel x:Name="pnlTermos" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,14,0,0" Visibility="Collapsed">
          <CheckBox x:Name="cbTermos" Style="{StaticResource Alavanca}" VerticalAlignment="Center" Margin="0,0,10,0"><CheckBox.LayoutTransform><ScaleTransform ScaleX="0.7" ScaleY="0.7"/></CheckBox.LayoutTransform></CheckBox>
          <TextBlock x:Name="stTermos" Text="Li e aceito os " FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
          <Button x:Name="btLerTermos" Style="{StaticResource Seg}" Padding="0" VerticalAlignment="Center"><TextBlock Text="Termos de Uso" FontSize="13" Foreground="#0071E3" TextDecorations="Underline"/></Button>
        </StackPanel>
        <StackPanel x:Name="pnlLembrar" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,14,0,0">
          <CheckBox x:Name="cbLembrar" Style="{StaticResource Alavanca}" VerticalAlignment="Center" Margin="0,0,10,0"><CheckBox.LayoutTransform><ScaleTransform ScaleX="0.7" ScaleY="0.7"/></CheckBox.LayoutTransform></CheckBox>
          <TextBlock Text="Abrir sempre direto na minha escolha" FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
        </StackPanel>
        <TextBlock x:Name="stVersaoPc" FontSize="12" Foreground="{StaticResource Cinza}" HorizontalAlignment="Center" Margin="0,22,0,2" Text=" "/>
      </StackPanel>
    </Grid>
    <!-- ======================= INICIO ======================= -->
    <StackPanel x:Name="pgInicio" Visibility="Collapsed">
      <Grid>
        <StackPanel Orientation="Horizontal">
          <Image x:Name="imgIcone" Width="48" Height="48" Margin="0,0,13,0" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality"/>
          <StackPanel VerticalAlignment="Center">
            <TextBlock Text="Orbis" FontSize="28" FontWeight="Bold" Foreground="#1D1D1F"/>
            <TextBlock x:Name="stSaudacao" Text=" " FontSize="13" Foreground="{StaticResource Cinza}"/>
          </StackPanel>
        </StackPanel>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
        <Button x:Name="btTema" Style="{StaticResource Seg}" Padding="0" Margin="0,0,10,0" ToolTip="Claro / escuro" VerticalAlignment="Center">
          <Border Width="70" Height="36" CornerRadius="18" Background="#E6E8F0" Padding="4">
            <Grid>
              <TextBlock Text="&#xE706;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="7,0,0,0"/>
              <TextBlock Text="&#xE708;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,7,0"/>
              <Border x:Name="knTema" Width="28" Height="28" CornerRadius="14" Background="#FFFFFE" HorizontalAlignment="Left">
                <Border.Effect><DropShadowEffect BlurRadius="8" ShadowDepth="1" Direction="270" Opacity="0.3" Color="#000000"/></Border.Effect>
                <Border.RenderTransform><TranslateTransform/></Border.RenderTransform>
                <TextBlock x:Name="icTema" Text="&#xE706;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#FF9F0A" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
            </Grid>
          </Border>
        </Button>
        <Border Background="#E6E8F0" CornerRadius="11" Padding="3" VerticalAlignment="Center">
          <Grid x:Name="trkModo" Width="188">
            <Border x:Name="thModo" Style="{StaticResource Pilula}" CornerRadius="9"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
            <UniformGrid Columns="2">
              <Button x:Name="segBasico" Style="{StaticResource Seg}" Content="Básico"/>
              <Button x:Name="segAvancado" Style="{StaticResource Seg}" Content="Avançado"/>
            </UniformGrid>
          </Grid>
        </Border>
        </StackPanel>
      </Grid>

      <Border Background="#E6E8F0" CornerRadius="15" Padding="3" Margin="0,18,0,0">
        <Grid x:Name="trkArea">
          <Border x:Name="thArea" Style="{StaticResource Pilula}" CornerRadius="12"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
          <UniformGrid Columns="3">
            <Button x:Name="arJogos" Style="{StaticResource Seg}" Padding="10,9"><StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
              <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#6B4CF6" VerticalAlignment="Center" Margin="0,1,9,0"/>
              <StackPanel><TextBlock Text="Jogos" FontSize="15" FontWeight="SemiBold"/><TextBlock Text="FPS e desempenho" Style="{StaticResource Sub}"/></StackPanel></StackPanel></Button>
            <Button x:Name="arTrabalho" Style="{StaticResource Seg}" Padding="10,9"><StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
              <TextBlock Text="&#xE821;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#12A08E" VerticalAlignment="Center" Margin="0,1,9,0"/>
              <StackPanel><TextBlock Text="Trabalho" FontSize="15" FontWeight="SemiBold"/><TextBlock Text="docs e dia a dia" Style="{StaticResource Sub}"/></StackPanel></StackPanel></Button>
            <Button x:Name="arAmbos" Style="{StaticResource Seg}" Padding="10,9"><StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
              <TextBlock Text="&#xE8AB;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#2878FF" VerticalAlignment="Center" Margin="0,1,9,0"/>
              <StackPanel><TextBlock Text="Os dois" FontSize="15" FontWeight="SemiBold"/><TextBlock Text="trabalhar e jogar" Style="{StaticResource Sub}"/></StackPanel></StackPanel></Button>
          </UniformGrid>
        </Grid>
      </Border>

      <StackPanel x:Name="pnlJogos">
      <UniformGrid Columns="4" Margin="0,16,0,0">
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic E945 orange 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Energia"/></StackPanel>
          <TextBlock x:Name="stPerfil" Style="{StaticResource Valor}" Text="—"/>
          <Grid Height="5" Margin="0,10,0,1"><Border CornerRadius="2.5" Background="{StaticResource Trilho}"/>
            <Border x:Name="brPerfil" CornerRadius="2.5" Background="#FF9500" RenderTransformOrigin="0,0.5"><Border.RenderTransform><ScaleTransform ScaleX="0"/></Border.RenderTransform></Border></Grid>
        </StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic E95F green 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Carregador"/></StackPanel>
          <TextBlock x:Name="stTomada" Style="{StaticResource Valor}" Text="—"/>
          <Grid Height="5" Margin="0,10,0,1"><Border CornerRadius="2.5" Background="{StaticResource Trilho}"/>
            <Border x:Name="brTomada" CornerRadius="2.5" Background="#34C759" RenderTransformOrigin="0,0.5"><Border.RenderTransform><ScaleTransform ScaleX="0"/></Border.RenderTransform></Border></Grid>
        </StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic E964 purple 26]]<TextBlock Style="{StaticResource Rotulo}" Text="RAM livre"/></StackPanel>
          <TextBlock x:Name="stRam" Style="{StaticResource Valor}" Text="—"/>
          <Grid Height="5" Margin="0,10,0,1"><Border CornerRadius="2.5" Background="{StaticResource Trilho}"/>
            <Border x:Name="brRam" CornerRadius="2.5" Background="#AF52DE" RenderTransformOrigin="0,0.5"><Border.RenderTransform><ScaleTransform ScaleX="0"/></Border.RenderTransform></Border></Grid>
        </StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic E9CA red 26]]<TextBlock Style="{StaticResource Rotulo}" Text="CPU"/></StackPanel>
          <TextBlock x:Name="stTemp" Style="{StaticResource Valor}" Text="—"/>
          <Grid Height="5" Margin="0,10,0,1"><Border CornerRadius="2.5" Background="{StaticResource Trilho}"/>
            <Border x:Name="brTemp" CornerRadius="2.5" Background="#34C759" RenderTransformOrigin="0,0.5"><Border.RenderTransform><ScaleTransform ScaleX="0"/></Border.RenderTransform></Border></Grid>
        </StackPanel></ContentControl>
      </UniformGrid>

      <Button x:Name="btJogar" Style="{StaticResource BtnCard}" Background="{StaticResource Destaque}" BorderBrush="White" Foreground="White"
              Padding="18,16" Margin="0,18,0,0" HorizontalContentAlignment="Stretch">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Border Width="56" Height="56" CornerRadius="17" Background="#2EFFFFFF" VerticalAlignment="Center">
            <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Icones}" FontSize="30" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <StackPanel Grid.Column="1" Margin="16,0,0,0" VerticalAlignment="Center">
            <TextBlock Text="Preparar para jogar" FontSize="22" FontWeight="SemiBold" Foreground="White"/>
            <TextBlock Text="Escolha as alavancas, clique em Pronto e jogue" FontSize="13" Foreground="#E1E6FF" Margin="0,2,0,0"/>
          </StackPanel>
          <Border Grid.Column="2" Width="34" Height="34" CornerRadius="17" Background="#2EFFFFFF" VerticalAlignment="Center">
            <TextBlock Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="2,0,0,0"/>
          </Border>
        </Grid>
      </Button>

      <Grid x:Name="pnlVigia" Margin="6,11,4,0" Visibility="Collapsed">
        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
          <Grid Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center">
            <Ellipse x:Name="dotPulso" Fill="#34C759" Opacity="0" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><ScaleTransform/></Ellipse.RenderTransform></Ellipse>
            <Ellipse x:Name="dotVigia" Width="8" Height="8" Fill="#34C759"/>
          </Grid>
          <TextBlock x:Name="stVigia" FontSize="13" Foreground="#1D1D1F" VerticalAlignment="Center"/>
        </StackPanel>
        <Button x:Name="btPararVigia" Style="{StaticResource Seg}" HorizontalAlignment="Right" Padding="6,2">
          <TextBlock Text="Parar" FontSize="13" Foreground="#0071E3"/></Button>
      </Grid>

      <Button x:Name="btMeusJogos" Style="{StaticResource BtnCard}" Margin="0,12,0,0" HorizontalContentAlignment="Stretch">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          [[ic E7FC indigo 34]]
          <StackPanel Grid.Column="1" Margin="12,0,0,0" VerticalAlignment="Center">
            <TextBlock Text="Meus jogos" FontWeight="SemiBold" FontSize="15"/>
            <TextBlock x:Name="stMeusJogosSub" Style="{StaticResource Sub}" Text="a melhor configuração de cada jogo"/>
          </StackPanel>
          <TextBlock Grid.Column="2" Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
        </Grid>
      </Button>

      <Button x:Name="btRaioX" Style="{StaticResource BtnCard}" Margin="0,12,0,0" HorizontalContentAlignment="Stretch">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          [[ic E9D9 blue 34]]
          <StackPanel Grid.Column="1" Margin="12,0,0,0" VerticalAlignment="Center">
            <TextBlock Text="Raio-X: por que está lento?" FontWeight="SemiBold" FontSize="15"/>
            <TextBlock Style="{StaticResource Sub}" Text="descobre o motivo agora e diz o que fazer, com nota de saúde do PC"/>
          </StackPanel>
          <TextBlock Grid.Column="2" Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
        </Grid>
      </Button>
      <Button x:Name="btImpacto" Style="{StaticResource BtnCard}" Margin="0,12,0,0" HorizontalContentAlignment="Stretch">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          [[ic E7BA red 34]]
          <StackPanel Grid.Column="1" Margin="12,0,0,0" VerticalAlignment="Center">
            <TextBlock Text="Impacto alto" FontWeight="SemiBold" FontSize="15"/>
            <TextBlock Style="{StaticResource Sub}" Text="ganha mais, mas tem um preço: cada uma explica o risco antes"/>
          </StackPanel>
          <TextBlock Grid.Column="2" Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
        </Grid>
      </Button>
      <TextBlock Style="{StaticResource Secao}" Text="Perfil de energia"/>
      <Border Background="#E6E8F0" CornerRadius="14" Padding="3">
        <Grid x:Name="trkPerfil">
          <Border x:Name="thPerfil" Style="{StaticResource Pilula}" CornerRadius="12"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
          <UniformGrid Columns="3">
            <Button x:Name="segDesemp" Style="{StaticResource Seg}" Padding="10,9"><StackPanel>
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                <TextBlock Text="&#xEC4A;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#FF8A00" VerticalAlignment="Center" Margin="0,1,7,0"/>
                <TextBlock Text="Desempenho" FontSize="14" FontWeight="SemiBold"/></StackPanel>
              <TextBlock Text="para jogar" Style="{StaticResource Sub}" HorizontalAlignment="Center"/></StackPanel></Button>
            <Button x:Name="segFresco" Style="{StaticResource Seg}" Padding="10,9"><StackPanel>
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                <TextBlock Text="&#xEA38;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#2BA8E0" VerticalAlignment="Center" Margin="0,1,7,0"/>
                <TextBlock Text="Fresco" FontSize="14" FontWeight="SemiBold"/></StackPanel>
              <TextBlock Text="mais frio" Style="{StaticResource Sub}" HorizontalAlignment="Center"/></StackPanel></Button>
            <Button x:Name="segNormal" Style="{StaticResource Seg}" Padding="10,9"><StackPanel>
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                <TextBlock Text="&#xEC0A;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#28B446" VerticalAlignment="Center" Margin="0,1,7,0"/>
                <TextBlock Text="Normal" FontSize="14" FontWeight="SemiBold"/></StackPanel>
              <TextBlock Text="dia a dia" Style="{StaticResource Sub}" HorizontalAlignment="Center"/></StackPanel></Button>
          </UniformGrid>
        </Grid>
      </Border>

      <StackPanel x:Name="pnlAvancado">
        <TextBlock Style="{StaticResource Secao}" Text="Ao vivo"/>
        <UniformGrid Columns="4">
          <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
            <StackPanel Orientation="Horizontal">[[ic E950 blue 22]]<TextBlock Style="{StaticResource Rotulo}" Text="Uso da CPU"/></StackPanel>
            <TextBlock x:Name="stCpu" Style="{StaticResource Valor}" FontSize="16" Margin="0,8,0,0" Text="—"/></StackPanel></ContentControl>
          <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
            <StackPanel Orientation="Horizontal">[[ic E895 teal 22]]<TextBlock Style="{StaticResource Rotulo}" Text="Ventoinhas (rpm)"/></StackPanel>
            <TextBlock x:Name="stFans" Style="{StaticResource Valor}" FontSize="16" Margin="0,8,0,0" Text="—"/></StackPanel></ContentControl>
          <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
            <StackPanel Orientation="Horizontal">[[ic E7F8 indigo 22]]<TextBlock Style="{StaticResource Rotulo}" Text="Modo Acer"/></StackPanel>
            <TextBlock x:Name="stAcer" Style="{StaticResource Valor}" FontSize="16" Margin="0,8,0,0" Text="—"/></StackPanel></ContentControl>
          <ContentControl Style="{StaticResource Card}"><StackPanel>
            <StackPanel Orientation="Horizontal">[[ic E713 gray 22]]<TextBlock Style="{StaticResource Rotulo}" Text="Ventoinha"/></StackPanel>
            <TextBlock x:Name="stVent" Style="{StaticResource Valor}" FontSize="16" Margin="0,8,0,0" Text="—"/></StackPanel></ContentControl>
        </UniformGrid>

        <TextBlock Style="{StaticResource Secao}" Text="Painel técnico"/>
        <ContentControl Style="{StaticResource Card}" Padding="20,14">
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="28"/><ColumnDefinition/></Grid.ColumnDefinitions>
            <StackPanel>
              <TextBlock Style="{StaticResource Grupo}" Text="PROCESSADOR" Foreground="#2878FF"/>
              <Grid Margin="0,4"><TextBlock Text="Modelo" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkCpuNome" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Núcleos / threads" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkCpuNt" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Clock agora" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkCpuClk" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Uso" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkCpuUso" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Temperatura" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkCpuTemp" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <TextBlock Style="{StaticResource Grupo}" Text="MEMÓRIA" Foreground="#2878FF" Margin="0,12,0,6"/>
              <Grid Margin="0,4"><TextBlock Text="Total" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkRamTot" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Em uso" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkRamUso" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Velocidade" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkRamVel" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Canal" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkRamCanal" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
            </StackPanel>
            <StackPanel Grid.Column="2">
              <TextBlock Style="{StaticResource Grupo}" Text="GRÁFICOS" Foreground="#2878FF"/>
              <Grid Margin="0,4"><TextBlock Text="Placa principal" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkGpu" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Driver" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkGpuDrv" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Dedicada" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkGpuDed" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Tela" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkTela" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <TextBlock Style="{StaticResource Grupo}" Text="SISTEMA" Foreground="#2878FF" Margin="0,12,0,6"/>
              <Grid Margin="0,4"><TextBlock Text="Windows" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkWin" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Ligado há" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkUptime" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Processos" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkProc" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Disco" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkDisco" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
              <Grid Margin="0,4"><TextBlock Text="Ventoinhas" Style="{StaticResource Sub}" FontSize="12.5"/><TextBlock x:Name="tkFans" HorizontalAlignment="Right" FontFamily="Cascadia Mono, Consolas" FontSize="12.5" Foreground="#1D1D1F" TextTrimming="CharacterEllipsis" MaxWidth="200" Text="—"/></Grid>
            </StackPanel>
          </Grid>
        </ContentControl>
      </StackPanel>

      <StackPanel>
        <TextBlock x:Name="secVent" Style="{StaticResource Secao}" Text="Ventoinhas"/>        <Grid x:Name="grdVent">
          <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Border Background="#ECEDF2" CornerRadius="14" Padding="4" ToolTip="Nível fixo das ventoinhas. No Auto o notebook decide; com nível fixo o processador continua se protegendo sozinho se esquentar.">
            <Grid x:Name="trkFan">
              <Border x:Name="thFan" Style="{StaticResource Pilula}" CornerRadius="11"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
              <UniformGrid Columns="4">
                <Button x:Name="fvAuto" Style="{StaticResource Seg}" Padding="6,11"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE895;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="#2BA8E0" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock Text="Auto" FontWeight="SemiBold"/></StackPanel></Button>
                <Button x:Name="fv50" Style="{StaticResource Seg}" Padding="6,11"><TextBlock Text="50%" FontWeight="SemiBold"/></Button>
                <Button x:Name="fv70" Style="{StaticResource Seg}" Padding="6,11"><TextBlock Text="70%" FontWeight="SemiBold"/></Button>
                <Button x:Name="fvMax" Style="{StaticResource Seg}" Padding="6,11"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xEC4A;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="#FF8A00" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock Text="Máximo" FontWeight="SemiBold"/></StackPanel></Button>
              </UniformGrid>
            </Grid>
          </Border>
          <Button x:Name="btNitro" Grid.Column="1" Style="{StaticResource BtnCard}" Margin="10,0,0,0" Padding="14,10" Visibility="Collapsed" ToolTip="Abrir o app da Acer"><StackPanel Orientation="Horizontal">[[ic E8A7 gray 26]]<TextBlock x:Name="txNitro" Text="NitroSense" Margin="10,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        </Grid>

        <TextBlock Style="{StaticResource Secao}" Text="Ferramentas"/>
        <Button x:Name="btExtras" Style="{StaticResource BtnCard}" Margin="0,0,0,10" HorizontalContentAlignment="Stretch">
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic E734 pink 32]]
            <StackPanel Grid.Column="1" Margin="12,0,0,0" VerticalAlignment="Center">
              <TextBlock Text="Recursos extras" FontWeight="SemiBold"/>
              <TextBlock Style="{StaticResource Sub}" Text="automático, histórico, ping, bateria 80%"/>
            </StackPanel>
            <TextBlock Grid.Column="2" Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
          </Grid>
        </Button>
        <UniformGrid Columns="3">
          <Button x:Name="btInicio" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E7E8 indigo 28]]<TextBlock Text="Inicialização" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btPc" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E7F8 blue 28]]<TextBlock Text="Meu computador" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btLimpeza" Style="{StaticResource BtnCard}" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic EA99 teal 28]]<TextBlock Text="Limpeza" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btDiag" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E9D9 green 28]]<TextBlock Text="Diagnóstico" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btGpu" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E7F4 purple 28]]<TextBlock Text="Checar GPU" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btRestaurar" Style="{StaticResource BtnCard}" BorderBrush="#D70015" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic E777 red 28]]<TextBlock Text="Restaurar tudo" Foreground="#D70015" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btPlacar" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E9F9 indigo 28]]<TextBlock Text="Placar do PC" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btAquec" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E9CA red 28]]<TextBlock Text="Teste de calor" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
          <Button x:Name="btConfig" Style="{StaticResource BtnCard}"><StackPanel Orientation="Horizontal">[[ic E713 gray 28]]<TextBlock Text="Configurações" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        </UniformGrid>
      </StackPanel>
      </StackPanel>

      <!-- ======================= AREA TRABALHO ======================= -->
      <StackPanel x:Name="pnlTrabalho" Visibility="Collapsed">
      <UniformGrid Columns="4" Margin="0,16,0,0">
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic E895 blue 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Windows"/></StackPanel>
          <TextBlock x:Name="stTrUpd" Style="{StaticResource Valor}" Text="—"/>
          <TextBlock x:Name="stTrUpdSub" Style="{StaticResource Sub}" Margin="0,3,0,0" Text=" "/>
        </StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic E964 indigo 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Drivers"/></StackPanel>
          <TextBlock x:Name="stTrDrv" Style="{StaticResource Valor}" Text="—"/>
          <TextBlock x:Name="stTrDrvSub" Style="{StaticResource Sub}" Margin="0,3,0,0" Text=" "/>
        </StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic EDA2 teal 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Disco livre"/></StackPanel>
          <TextBlock x:Name="stTrDisco" Style="{StaticResource Valor}" Text="—"/>
          <Grid Height="5" Margin="0,10,0,1"><Border CornerRadius="2.5" Background="{StaticResource Trilho}"/>
            <Border x:Name="brTrDisco" CornerRadius="2.5" Background="#12B5A0" RenderTransformOrigin="0,0.5"><Border.RenderTransform><ScaleTransform ScaleX="0"/></Border.RenderTransform></Border></Grid>
        </StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}"><StackPanel>
          <StackPanel Orientation="Horizontal">[[ic E74D orange 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Lixo"/></StackPanel>
          <TextBlock x:Name="stTrLixo" Style="{StaticResource Valor}" Text="—"/>
          <TextBlock x:Name="stTrLixoSub" Style="{StaticResource Sub}" Margin="0,3,0,0" Text="para limpar"/>
        </StackPanel></ContentControl>
      </UniformGrid>

      <Button x:Name="btFaxina" Style="{StaticResource BtnCard}" Background="{StaticResource DestaqueTrab}" BorderBrush="White" Foreground="White"
              Padding="18,16" Margin="0,18,0,0" HorizontalContentAlignment="Stretch">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Border Width="56" Height="56" CornerRadius="17" Background="#2EFFFFFF" VerticalAlignment="Center">
            <TextBlock Text="&#xE9F5;" FontFamily="{StaticResource Icones}" FontSize="28" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <StackPanel Grid.Column="1" Margin="16,0,0,0" VerticalAlignment="Center">
            <TextBlock Text="Deixar o PC em dia" FontSize="22" FontWeight="SemiBold" Foreground="White"/>
            <TextBlock Text="Limpeza segura: temporários, lixeira, cache e sobras" FontSize="13" Foreground="#E0FBF6" Margin="0,2,0,0"/>
          </StackPanel>
          <Border Grid.Column="2" Width="34" Height="34" CornerRadius="17" Background="#2EFFFFFF" VerticalAlignment="Center">
            <TextBlock Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="2,0,0,0"/>
          </Border>
        </Grid>
      </Button>

      <Button x:Name="btRaioXT" Style="{StaticResource BtnCard}" Margin="0,12,0,0" HorizontalContentAlignment="Stretch">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          [[ic E9D9 blue 34]]
          <StackPanel Grid.Column="1" Margin="12,0,0,0" VerticalAlignment="Center">
            <TextBlock Text="Raio-X: por que está lento?" FontWeight="SemiBold" FontSize="15"/>
            <TextBlock Style="{StaticResource Sub}" Text="descobre o motivo agora e diz o que fazer, com nota de saúde do PC"/>
          </StackPanel>
          <TextBlock Grid.Column="2" Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
        </Grid>
      </Button>
      <TextBlock Style="{StaticResource Secao}" Text="Ferramentas"/>
      <UniformGrid Columns="4">
        <Button x:Name="btTrUpd" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E895 blue 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Atualizações"/><TextBlock Style="{StaticResource Sub}" Text="Windows, drivers"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrDup" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E8C8 purple 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Duplicados"/><TextBlock Style="{StaticResource Sub}" Text="repetidos"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrNav" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E774 teal 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Navegadores"/><TextBlock Style="{StaticResource Sub}" Text="memória e abas"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrIni" Style="{StaticResource BtnCard}" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic E7E8 indigo 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Inicialização"/><TextBlock Style="{StaticResource Sub}" Text="ligar mais rápido"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrSaude" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E95E green 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Bateria e SSD"/><TextBlock Style="{StaticResource Sub}" Text="saúde"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrGpu" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E7F4 purple 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Placa de vídeo"/><TextBlock Style="{StaticResource Sub}" Text="app por app"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrPc" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E7F8 gray 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Meu PC"/><TextBlock Style="{StaticResource Sub}" Text="o que ele tem"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrRest" Style="{StaticResource BtnCard}" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic E777 red 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Restaurar"/><TextBlock Style="{StaticResource Sub}" Text="tudo como era"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrModo" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E821 teal 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Vou trabalhar"/><TextBlock Style="{StaticResource Sub}" Text="PC silencioso"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrLigar" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E916 orange 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Ao ligar"/><TextBlock Style="{StaticResource Sub}" Text="tempo e atrasos"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrDns" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E774 blue 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Internet"/><TextBlock Style="{StaticResource Sub}" Text="abrir sites"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrImpacto" Style="{StaticResource BtnCard}" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic E7BA red 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Impacto alto"/><TextBlock Style="{StaticResource Sub}" Text="com aviso"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrGrandes" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E8B7 orange 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Arq. grandes"/><TextBlock Style="{StaticResource Sub}" Text="o que ocupa"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrReparar" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E90F teal 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Reparar"/><TextBlock Style="{StaticResource Sub}" Text="conserta erros"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrPlacar" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E9F9 indigo 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Placar"/><TextBlock Style="{StaticResource Sub}" Text="antes e depois"/></StackPanel></StackPanel></Button>
        <Button x:Name="btTrConfig" Style="{StaticResource BtnCard}"><StackPanel Orientation="Horizontal">[[ic E713 gray 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Configurações"/><TextBlock Style="{StaticResource Sub}" Text="do Orbis"/></StackPanel></StackPanel></Button>
      </UniformGrid>
      </StackPanel>

      <StackPanel x:Name="pnlAmbos" Visibility="Collapsed">
      <UniformGrid Columns="4" Margin="0,16,0,0">
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel><StackPanel Orientation="Horizontal">[[ic E945 orange 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Energia"/></StackPanel><TextBlock Style="{StaticResource Valor}" Text="{Binding Text, ElementName=stPerfil}"/></StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel><StackPanel Orientation="Horizontal">[[ic E964 purple 26]]<TextBlock Style="{StaticResource Rotulo}" Text="RAM livre"/></StackPanel><TextBlock Style="{StaticResource Valor}" Text="{Binding Text, ElementName=stRam}"/></StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}" Margin="0,0,10,0"><StackPanel><StackPanel Orientation="Horizontal">[[ic EDA2 teal 26]]<TextBlock Style="{StaticResource Rotulo}" Text="Disco livre"/></StackPanel><TextBlock Style="{StaticResource Valor}" Text="{Binding Text, ElementName=stTrDisco}"/></StackPanel></ContentControl>
        <ContentControl Style="{StaticResource Card}" Margin="0"><StackPanel><StackPanel Orientation="Horizontal">[[ic E9CA red 26]]<TextBlock Style="{StaticResource Rotulo}" Text="CPU"/></StackPanel><TextBlock Style="{StaticResource Valor}" Text="{Binding Text, ElementName=stTemp}"/></StackPanel></ContentControl>
      </UniformGrid>
      <UniformGrid Columns="2" Margin="0,18,0,0">
        <Button x:Name="btAmTrab" Style="{StaticResource BtnCard}" Background="{StaticResource DestaqueTrab}" BorderBrush="White" Foreground="White" Padding="20,20" Margin="0,0,6,0" HorizontalContentAlignment="Stretch">
          <StackPanel>
            <TextBlock Text="&#xE821;" FontFamily="{StaticResource Icones}" FontSize="32" Foreground="White" HorizontalAlignment="Left"/>
            <TextBlock Text="Vou trabalhar" FontSize="22" FontWeight="SemiBold" Foreground="White" Margin="0,14,0,0"/>
            <TextBlock Text="Energia normal, PC silencioso e programas de jogos fechados" FontSize="13" Foreground="#E1E6FF" TextWrapping="Wrap" Margin="0,3,0,0" Height="36"/>
          </StackPanel>
        </Button>
        <Button x:Name="btAmJogar" Style="{StaticResource BtnCard}" Background="{StaticResource Destaque}" BorderBrush="White" Foreground="White" Padding="20,20" Margin="6,0,0,0" HorizontalContentAlignment="Stretch">
          <StackPanel>
            <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Icones}" FontSize="32" Foreground="White" HorizontalAlignment="Left"/>
            <TextBlock Text="Vou jogar" FontSize="22" FontWeight="SemiBold" Foreground="White" Margin="0,14,0,0"/>
            <TextBlock Text="Escolha as alavancas, clique em Pronto e abra o jogo" FontSize="13" Foreground="#E1E6FF" TextWrapping="Wrap" Margin="0,3,0,0" Height="36"/>
          </StackPanel>
        </Button>
      </UniformGrid>
      <TextBlock Style="{StaticResource Secao}" Text="Cuidar do PC"/>
      <UniformGrid Columns="4">
        <Button x:Name="btAmFaxina" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E9F5 teal 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Limpar"/><TextBlock Style="{StaticResource Sub}" Text="cache e sobras"/></StackPanel></StackPanel></Button>
        <Button x:Name="btAmRaio" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E9D9 blue 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Raio-X"/><TextBlock Style="{StaticResource Sub}" Text="o que pesa"/></StackPanel></StackPanel></Button>
        <Button x:Name="btAmLigar" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E916 orange 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Ao ligar"/><TextBlock Style="{StaticResource Sub}" Text="tempo e atrasos"/></StackPanel></StackPanel></Button>
        <Button x:Name="btAmImpacto" Style="{StaticResource BtnCard}" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic E7BA red 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Impacto alto"/><TextBlock Style="{StaticResource Sub}" Text="com aviso"/></StackPanel></StackPanel></Button>
        <Button x:Name="btAmMeus" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E7FC indigo 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Meus jogos"/><TextBlock Style="{StaticResource Sub}" Text="melhor ajuste"/></StackPanel></StackPanel></Button>
        <Button x:Name="btAmUpd" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E895 blue 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Atualizações"/><TextBlock Style="{StaticResource Sub}" Text="Windows, drivers"/></StackPanel></StackPanel></Button>
        <Button x:Name="btAmIni" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E7E8 indigo 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Inicialização"/><TextBlock Style="{StaticResource Sub}" Text="ligar mais rápido"/></StackPanel></StackPanel></Button>
        <Button x:Name="btAmRest" Style="{StaticResource BtnCard}" Margin="0"><StackPanel Orientation="Horizontal">[[ic E777 red 28]]<StackPanel Margin="11,0,0,0"><TextBlock Text="Restaurar"/><TextBlock Style="{StaticResource Sub}" Text="tudo como era"/></StackPanel></StackPanel></Button>
      </UniformGrid>
      </StackPanel>

      <Grid Margin="4,14,0,0">
        <TextBlock x:Name="stMsg" Foreground="{StaticResource Cinza}" FontSize="12.5" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,0,130,0"/>
        <Button x:Name="btAjuda" Style="{StaticResource Seg}" HorizontalAlignment="Right" Padding="8,4">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE897;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
            <TextBlock Text="Como usar" FontSize="13" Foreground="#0071E3"/></StackPanel></Button>
      </Grid>
    </StackPanel>

    <!-- ======================= PREPARAR ======================= -->
    <StackPanel x:Name="pgPreparar" Visibility="Collapsed">
      <Button x:Name="btVoltarP" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,14">
        [[ic E7FC indigo 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Preparar para jogar" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>

      <ContentControl Style="{StaticResource Card}">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="22"/><ColumnDefinition/></Grid.ColumnDefinitions>
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic E945 orange 30]]
            <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="11,0,8,0">
              <TextBlock Style="{StaticResource Item}" Text="Perfil"/>
              <TextBlock Style="{StaticResource Sub}" Text="turbo ou frio"/>
            </StackPanel>
            <Border Grid.Column="2" Background="#ECEDF2" CornerRadius="9" Padding="2" VerticalAlignment="Center">
              <Grid x:Name="trkPP" Width="170">
                <Border x:Name="thPP" Style="{StaticResource Pilula}" CornerRadius="7"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
                <UniformGrid Columns="2">
                  <Button x:Name="ppDesemp" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="Desempenho"/>
                  <Button x:Name="ppFresco" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="Fresco"/>
                </UniformGrid>
              </Grid>
            </Border>
          </Grid>
          <Grid Grid.Column="2">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic E895 teal 30]]
            <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="11,0,8,0">
              <TextBlock x:Name="txSwVent" Style="{StaticResource Item}" Text="Ventoinhas no máximo"/>
              <TextBlock Style="{StaticResource Sub}" Text="mais frio, mais barulho"/>
            </StackPanel>
            <CheckBox x:Name="swVent" Grid.Column="2" Style="{StaticResource Alavanca}"/>
          </Grid>
        </Grid>
      </ContentControl>

      <Grid Margin="0,12,0,0">
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="12"/><ColumnDefinition/></Grid.ColumnDefinitions>
        <ContentControl Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Style="{StaticResource Grupo}" Text="ANTES DE JOGAR"/>
            <Grid Margin="0,7">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              [[ic E711 red 30]]
              <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Fechar programas"/>
                <TextBlock x:Name="stFecharSub" Style="{StaticResource Sub}" Text="Chrome, WhatsApp…"/></StackPanel>
              <CheckBox x:Name="swFechar" Grid.Column="2" Style="{StaticResource Alavanca}"/>
            </Grid>
            <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
            <Grid Margin="0,7">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              [[ic E719 pink 30]]
              <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Fechar launchers"/>
                <TextBlock Style="{StaticResource Sub}" Text="não p/ Fortnite, CS2, Valorant"/></StackPanel>
              <CheckBox x:Name="swLaunchers" Grid.Column="2" Style="{StaticResource Alavanca}"/>
            </Grid>
            <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
            <Grid Margin="0,7">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              [[ic E713 gray 30]]
              <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Ajustes do Windows"/>
                <TextBlock Style="{StaticResource Sub}" Text="Jogo, Wi-Fi sem picos, teclado"/></StackPanel>
              <CheckBox x:Name="swAjustes" Grid.Column="2" Style="{StaticResource Alavanca}"/>
            </Grid>
            <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
            <Grid Margin="0,7">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              [[ic E774 blue 30]]
              <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Limpar cache de internet"/>
                <TextBlock Style="{StaticResource Sub}" Text="só se um site não abre; não dá FPS"/></StackPanel>
              <CheckBox x:Name="swDns" Grid.Column="2" Style="{StaticResource Alavanca}"/>
            </Grid>
          </StackPanel>
        </ContentControl>
        <ContentControl Grid.Column="2" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Style="{StaticResource Grupo}" Text="DURANTE O JOGO"/>
            <Grid Margin="0,7">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              [[ic EC4A orange 30]]
              <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Prioridade alta"/>
                <TextBlock Style="{StaticResource Sub}" Text="acha o jogo sozinho"/></StackPanel>
              <CheckBox x:Name="swPrioridade" Grid.Column="2" Style="{StaticResource Alavanca}"/>
            </Grid>
            <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
            <Grid Margin="0,7">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              [[ic E9CA red 30]]
              <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Vigiar temperatura"/>
                <TextBlock Style="{StaticResource Sub}" Text="avisa acima de 95 °C"/></StackPanel>
              <CheckBox x:Name="swTemp" Grid.Column="2" Style="{StaticResource Alavanca}"/>
            </Grid>
            <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
            <Grid Margin="0,7">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              [[ic EC0A green 30]]
              <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Ao sair, voltar ao Normal"/>
                <TextBlock Style="{StaticResource Sub}" Text="ventoinhas no automático"/></StackPanel>
              <CheckBox x:Name="swVoltar" Grid.Column="2" Style="{StaticResource Alavanca}"/>
            </Grid>
            <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
            <Grid Margin="0,7,0,0">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
              [[ic E8D6 green 30]]
              <StackPanel Grid.Column="1" Margin="11,0,0,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Spotify"/>
                <TextBlock Style="{StaticResource Sub}" Text="Leve = mesmo som, menos peso"/></StackPanel>
            </Grid>
            <Border Background="#ECEDF2" CornerRadius="9" Padding="2" Margin="41,8,0,0">
              <Grid x:Name="trkSp">
                <Border x:Name="thSp" Style="{StaticResource Pilula}" CornerRadius="7"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
                <UniformGrid Columns="3">
                  <Button x:Name="spNormal" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="Normal"/>
                  <Button x:Name="spLeve" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="Leve"/>
                  <Button x:Name="spFechar" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="Fechar"/>
                </UniformGrid>
              </Grid>
            </Border>
          </StackPanel>
        </ContentControl>
      </Grid>

      <Button x:Name="btPronto" Style="{StaticResource BtnCard}" Background="{StaticResource Destaque}" BorderBrush="White" Foreground="White"
              Padding="20,14" Margin="0,16,0,0" HorizontalContentAlignment="Center">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="White" VerticalAlignment="Center" Margin="0,2,10,0"/>
          <TextBlock Text="Pronto" FontSize="17" FontWeight="SemiBold" Foreground="White"/>
        </StackPanel>
      </Button>
    </StackPanel>

    <!-- ======================= TAREFA (progresso / resultado) ======================= -->
    <StackPanel x:Name="pgTarefa" Visibility="Collapsed">
      <Grid Margin="0,14,0,16">
        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Grid Width="54" Height="54" VerticalAlignment="Center">
          <Grid x:Name="tfCarregando">
            <Ellipse Stroke="#E2E4EC" StrokeThickness="4"/>
            <Path x:Name="tfSpin" Width="54" Height="54" Data="M 27,2 A 25,25 0 0 1 52,27" Stroke="#3B7BFF" StrokeThickness="4" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                  RenderTransformOrigin="0.5,0.5"><Path.RenderTransform><RotateTransform/></Path.RenderTransform></Path>
          </Grid>
          <Border x:Name="tfIcone" CornerRadius="27" Visibility="Collapsed" RenderTransformOrigin="0.5,0.5">
            <Border.RenderTransform><ScaleTransform/></Border.RenderTransform>
            <TextBlock x:Name="tfIconeG" FontFamily="{StaticResource Icones}" FontSize="25" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
        </Grid>
        <StackPanel Grid.Column="1" Margin="16,0,0,0" VerticalAlignment="Center">
          <TextBlock x:Name="tfTitulo" FontSize="26" FontWeight="Bold" Foreground="#1D1D1F"/>
          <TextBlock x:Name="tfCarregandoTxt" FontSize="13.5" Foreground="{StaticResource Cinza}" Margin="0,2,0,0" TextWrapping="Wrap"/>
        </StackPanel>
      </Grid>
      <ContentControl x:Name="tfCard" Style="{StaticResource Card}" Visibility="Collapsed" Padding="18,8">
        <StackPanel x:Name="tfLista"/>
      </ContentControl>
      <UniformGrid x:Name="tfBotoes" Columns="2" Margin="0,16,0,0" Visibility="Collapsed">
        <Button x:Name="btTfVoltar" Style="{StaticResource BtnCard}" Margin="0,0,10,0" HorizontalContentAlignment="Center">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE80F;" FontFamily="{StaticResource Icones}" FontSize="15" VerticalAlignment="Center" Margin="0,1,9,0"/>
            <TextBlock x:Name="tfVoltarTxt" Text="Voltar ao início"/></StackPanel></Button>
        <Button x:Name="btTfAcao" Style="{StaticResource BtnCard}" Background="{StaticResource DestaqueTrab}" BorderBrush="White" Foreground="White" HorizontalContentAlignment="Center" Margin="0,0,10,0" Visibility="Collapsed">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE896;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="White" VerticalAlignment="Center" Margin="0,1,9,0"/>
            <TextBlock x:Name="tfAcaoTxt" Text="Fazer" FontWeight="SemiBold" Foreground="White"/></StackPanel></Button>
        <Button x:Name="btTfFechar" Style="{StaticResource BtnCard}" Background="{StaticResource Destaque}" BorderBrush="White" Foreground="White" HorizontalContentAlignment="Center">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="White" VerticalAlignment="Center" Margin="0,1,9,0"/>
            <TextBlock Text="Fechar e jogar" FontWeight="SemiBold" Foreground="White"/></StackPanel></Button>
      </UniformGrid>
    </StackPanel>

    <!-- ======================= INICIALIZACAO ======================= -->
    <StackPanel x:Name="pgInicializacao" Visibility="Collapsed">
      <Button x:Name="btVoltarI" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
        [[ic E7E8 indigo 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Inicialização do Windows" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock Style="{StaticResource Sub}" FontSize="13" Margin="2,8,0,14" Text="Desligue o que não precisa abrir sozinho. O programa continua instalado."/>
      <ContentControl Style="{StaticResource Card}" Padding="18,6">
        <StackPanel x:Name="inLista"/>
      </ContentControl>
    </StackPanel>

    <!-- ======================= RECURSOS EXTRAS ======================= -->
    <StackPanel x:Name="pgExtras" Visibility="Collapsed">
      <Button x:Name="btVoltarE" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
        [[ic E734 pink 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Recursos extras" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock Style="{StaticResource Sub}" FontSize="13" Margin="2,8,0,14" TextWrapping="Wrap" Text="Tudo começa desligado. Ligue só o que quiser; desligar volta como era."/>
      <ContentControl Style="{StaticResource Card}">
        <StackPanel>
          <TextBlock Style="{StaticResource Grupo}" Text="FICAM LIGADOS (VOCÊ ESCOLHE)"/>
          <Grid Margin="0,7">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic E945 orange 30]]
            <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Preparar automático"/>
              <TextBlock Style="{StaticResource Sub}" Text="abriu o jogo, o notebook se prepara sozinho"/></StackPanel>
            <CheckBox x:Name="swxAuto" Grid.Column="2" Style="{StaticResource Alavanca}"/>
          </Grid>
          <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
          <Grid Margin="0,7">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic E81C purple 30]]
            <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Histórico de partidas"/>
              <TextBlock Style="{StaticResource Sub}" Text="temperatura e velocidade da CPU em cada jogo"/></StackPanel>
            <CheckBox x:Name="swxHist" Grid.Column="2" Style="{StaticResource Alavanca}"/>
          </Grid>
          <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
          <Grid Margin="0,7">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic E83F green 30]]
            <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Limite de carga 80%"/>
              <TextBlock x:Name="stxCargaSub" Style="{StaticResource Sub}" Text="a bateria dura anos a mais na tomada"/></StackPanel>
            <CheckBox x:Name="swxCarga" Grid.Column="2" Style="{StaticResource Alavanca}"/>
          </Grid>
          <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
          <Grid Margin="0,7">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic EA18 teal 30]]
            <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Ponto de restauração"/>
              <TextBlock Style="{StaticResource Sub}" Text="1x por semana, antes de preparar"/></StackPanel>
            <CheckBox x:Name="swxPonto" Grid.Column="2" Style="{StaticResource Alavanca}"/>
          </Grid>
          <Border Height="1" Background="{StaticResource Linha}" Margin="41,0,0,0"/>
          <Grid Margin="0,7">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            [[ic E708 indigo 30]]
            <StackPanel Grid.Column="1" Margin="11,0,8,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" Text="Jogo sem interrupção"/>
              <TextBlock Style="{StaticResource Sub}" Text="Windows não reinicia sozinho; download leve"/></StackPanel>
            <CheckBox x:Name="swxSemInt" Grid.Column="2" Style="{StaticResource Alavanca}"/>
          </Grid>
        </StackPanel>
      </ContentControl>
      <TextBlock Style="{StaticResource Secao}" Text="Só quando você clicar"/>
      <UniformGrid Columns="2">
        <Button x:Name="btxPing" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E701 blue 28]]<TextBlock Text="Teste de ping" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btxShader" Style="{StaticResource BtnCard}" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic E790 orange 28]]<TextBlock Text="Limpar cache de shaders" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btxSaude" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E95E green 28]]<TextBlock Text="Saúde bateria e SSD" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btxHist" Style="{StaticResource BtnCard}"><StackPanel Orientation="Horizontal">[[ic E81C purple 28]]<TextBlock Text="Ver histórico" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
      </UniformGrid>
      <TextBlock x:Name="stxMsg" Foreground="{StaticResource Cinza}" FontSize="12.5" Margin="4,14,0,0" TextWrapping="Wrap"/>
    </StackPanel>
    <!-- ======================= MEUS JOGOS ======================= -->
    <StackPanel x:Name="pgJogos" Visibility="Collapsed">
      <Button x:Name="btVoltarJ" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
        [[ic E7FC indigo 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Meus jogos" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock x:Name="stJgSub" Style="{StaticResource Sub}" FontSize="13" Margin="2,8,0,14" TextWrapping="Wrap" Text=" "/>
      <ContentControl x:Name="cdValorant" Style="{StaticResource Card}" Margin="0,0,0,12" Visibility="Collapsed">
        <StackPanel>
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
            <Image x:Name="imgVal" Width="40" Height="40" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality"/>
            <StackPanel Grid.Column="1" Margin="11,0,0,0" VerticalAlignment="Center"><TextBlock Style="{StaticResource Item}" FontWeight="SemiBold" Text="VALORANT"/>
              <TextBlock x:Name="stxResSub" Style="{StaticResource Sub}" Text="esticada = 4:3 ocupando a tela toda"/></StackPanel>
          </Grid>
          <Border Background="#ECEDF2" CornerRadius="9" Padding="2" Margin="51,10,0,0">
            <Grid x:Name="trkRes">
              <Border x:Name="thRes" Style="{StaticResource Pilula}" CornerRadius="7"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
              <UniformGrid Columns="3">
                <Button x:Name="rs720" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="1280x720"/>
                <Button x:Name="rs960" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="1280x960 esticada"/>
                <Button x:Name="rs768" Style="{StaticResource Seg}" Padding="4,5" FontSize="12.5" Content="1024x768 esticada"/>
              </UniformGrid>
            </Grid>
          </Border>
          <TextBlock x:Name="stValDicas" Style="{StaticResource Sub}" TextTrimming="None" TextWrapping="Wrap" Margin="51,10,0,0" LineHeight="19"/>
          <UniformGrid Columns="2" Margin="51,12,0,0">
            <Button x:Name="btxValorant" Style="{StaticResource BtnCard}" Background="{StaticResource Destaque}" BorderBrush="White" Foreground="White" Margin="0,0,8,0" Padding="12,9" HorizontalContentAlignment="Center"><TextBlock Text="Aplicar no jogo" FontWeight="SemiBold" Foreground="White"/></Button>
            <Button x:Name="btxValRest" Style="{StaticResource BtnCard}" Padding="12,9" HorizontalContentAlignment="Center"><TextBlock Text="Voltar como era"/></Button>
          </UniformGrid>
        </StackPanel>
      </ContentControl>

      <Button x:Name="btJgGpu" Style="{StaticResource BtnCard}" Margin="0,0,0,12" HorizontalContentAlignment="Stretch">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          [[ic E7F4 purple 34]]
          <StackPanel Grid.Column="1" Margin="12,0,0,0" VerticalAlignment="Center">
            <TextBlock Text="Placa de vídeo nos jogos" FontWeight="SemiBold" FontSize="14"/>
            <TextBlock Style="{StaticResource Sub}" Text="manda os jogos para a placa dedicada (só se ela existir e estiver boa)"/>
          </StackPanel>
          <TextBlock Grid.Column="2" Text="&#xE76C;" FontFamily="{StaticResource Icones}" FontSize="13" Foreground="{StaticResource Cinza}" VerticalAlignment="Center"/>
        </Grid>
      </Button>
      <StackPanel x:Name="jgLista"/>
      <Button x:Name="btJgGuia" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="4,6" Margin="0,4,0,0">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE82D;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Abrir o guia completo dos jogos" FontSize="13" Foreground="#0071E3"/></StackPanel></Button>
    </StackPanel>

    <!-- ======================= FAXINA ======================= -->
    <StackPanel x:Name="pgImpacto" Visibility="Collapsed">
      <Button x:Name="btVoltarX" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
        [[ic E7BA red 40]]
        <TextBlock x:Name="ipTitulo" Style="{StaticResource Titulo}" Text="Impacto alto" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock x:Name="ipSub" Style="{StaticResource Sub}" FontSize="13" Margin="2,8,0,14" TextWrapping="Wrap" TextTrimming="None"/>
      <ContentControl Style="{StaticResource Card}" Padding="18,6"><StackPanel x:Name="ipLista"/></ContentControl>
      <Button x:Name="btIpAcao" Style="{StaticResource BtnCard}" Background="{StaticResource Destaque}" BorderBrush="White" Foreground="White" Margin="0,16,0,0" Padding="16,13" HorizontalContentAlignment="Center" Visibility="Collapsed">
        <TextBlock x:Name="ipAcaoTxt" FontSize="15" FontWeight="SemiBold" Foreground="White"/></Button>
    </StackPanel>

    <StackPanel x:Name="pgFaxina" Visibility="Collapsed">
      <Button x:Name="btVoltarF" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
        [[ic E9F5 teal 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Deixar o PC em dia" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock Style="{StaticResource Sub}" FontSize="13" Margin="2,8,0,14" TextWrapping="Wrap" Text="Só sobras e cache. Seus documentos, fotos, senhas e abas não são tocados."/>
      <ContentControl Style="{StaticResource Card}" Padding="18,6">
        <StackPanel x:Name="fxLista"/>
      </ContentControl>
      <Button x:Name="btFxLimpar" Style="{StaticResource BtnCard}" Background="{StaticResource DestaqueTrab}" BorderBrush="White" Foreground="White" Margin="0,16,0,0" Padding="16,13" HorizontalContentAlignment="Center">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE9F5;" FontFamily="{StaticResource Icones}" FontSize="17" Foreground="White" VerticalAlignment="Center" Margin="0,1,10,0"/>
          <TextBlock x:Name="fxLimparTxt" Text="Limpar" FontSize="15" FontWeight="SemiBold" Foreground="White"/></StackPanel></Button>
    </StackPanel>

    <!-- ======================= DUPLICADOS ======================= -->
    <StackPanel x:Name="pgDuplicados" Visibility="Collapsed">
      <Button x:Name="btVoltarD" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
        [[ic E8C8 purple 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Arquivos duplicados" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock x:Name="stDpSub" Style="{StaticResource Sub}" FontSize="13" Margin="2,8,0,14" TextWrapping="Wrap" Text=" "/>
      <ContentControl Style="{StaticResource Card}" Padding="18,6">
        <StackPanel x:Name="dpLista"/>
      </ContentControl>
      <Button x:Name="btDpMover" Style="{StaticResource BtnCard}" Background="{StaticResource DestaqueTrab}" BorderBrush="White" Foreground="White" Margin="0,16,0,0" Padding="16,13" HorizontalContentAlignment="Center">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE74D;" FontFamily="{StaticResource Icones}" FontSize="17" Foreground="White" VerticalAlignment="Center" Margin="0,1,10,0"/>
          <TextBlock x:Name="dpMoverTxt" Text="Mover cópias para a Lixeira" FontSize="15" FontWeight="SemiBold" Foreground="White"/></StackPanel></Button>
    </StackPanel>

    <!-- ======================= DRIVERS ======================= -->
    <StackPanel x:Name="pgDrivers" Visibility="Collapsed">
      <Button x:Name="btVoltarDr" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
        [[ic E964 indigo 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Drivers" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock x:Name="stDrSub" Style="{StaticResource Sub}" FontSize="13" Margin="2,8,0,14" TextWrapping="Wrap" Text=" "/>
      <ContentControl Style="{StaticResource Card}" Padding="18,6">
        <StackPanel x:Name="drLista"/>
      </ContentControl>
      <Button x:Name="btDrInstalar" Style="{StaticResource BtnCard}" Background="{StaticResource DestaqueTrab}" BorderBrush="White" Foreground="White" Margin="0,16,0,0" Padding="16,13" HorizontalContentAlignment="Center">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE896;" FontFamily="{StaticResource Icones}" FontSize="17" Foreground="White" VerticalAlignment="Center" Margin="0,1,10,0"/>
          <TextBlock x:Name="drInstalarTxt" Text="Instalar selecionados" FontSize="15" FontWeight="SemiBold" Foreground="White"/></StackPanel></Button>
    </StackPanel>

    <!-- ======================= CONFIGURACOES ======================= -->
    <StackPanel x:Name="pgConfig" Visibility="Collapsed">
      <Button x:Name="btVoltarC" Style="{StaticResource Seg}" HorizontalAlignment="Left" Padding="0,2">
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#0071E3" VerticalAlignment="Center" Margin="0,1,6,0"/>
          <TextBlock Text="Voltar" FontSize="14" Foreground="#0071E3"/></StackPanel></Button>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,14">
        [[ic E713 gray 40]]
        <TextBlock Style="{StaticResource Titulo}" Text="Configurações" Margin="12,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
      <TextBlock Style="{StaticResource Secao}" Text="Ao abrir" Margin="4,0,0,9"/>
      <ContentControl Style="{StaticResource Card}" Padding="18,12">
        <StackPanel>
          <TextBlock Style="{StaticResource Item}" Text="Abrir em"/>
          <Border Background="#ECEDF2" CornerRadius="10" Padding="3" Margin="0,8,0,4">
            <Grid x:Name="trkCfArea">
              <Border x:Name="thCfArea" Style="{StaticResource Pilula}" CornerRadius="8"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
              <UniformGrid Columns="4">
                <Button x:Name="cfPerg" Style="{StaticResource Seg}" Padding="6,7" FontSize="13" Content="Perguntar"/>
                <Button x:Name="cfJog" Style="{StaticResource Seg}" Padding="6,7" FontSize="13" Content="Jogos"/>
                <Button x:Name="cfTrab" Style="{StaticResource Seg}" Padding="6,7" FontSize="13" Content="Trabalho"/>
                <Button x:Name="cfAmb" Style="{StaticResource Seg}" Padding="6,7" FontSize="13" Content="Os dois"/>
              </UniformGrid>
            </Grid>
          </Border>
          <TextBlock Style="{StaticResource Item}" Text="Tema" Margin="0,10,0,0"/>
          <Border Background="#ECEDF2" CornerRadius="10" Padding="3" Margin="0,8,0,4">
            <Grid x:Name="trkCfTema">
              <Border x:Name="thCfTema" Style="{StaticResource Pilula}" CornerRadius="8"><Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
              <UniformGrid Columns="3">
                <Button x:Name="cfEsc" Style="{StaticResource Seg}" Padding="6,7" FontSize="13" Content="Escuro"/>
                <Button x:Name="cfCla" Style="{StaticResource Seg}" Padding="6,7" FontSize="13" Content="Claro"/>
                <Button x:Name="cfWin" Style="{StaticResource Seg}" Padding="6,7" FontSize="13" Content="Igual ao Windows"/>
              </UniformGrid>
            </Grid>
          </Border>
        </StackPanel>
      </ContentControl>
      <TextBlock Style="{StaticResource Secao}" Text="Uso"/>
      <ContentControl Style="{StaticResource Card}" Padding="18,4">
        <StackPanel>
          <Grid Margin="0,11">
            <StackPanel Margin="0,0,70,0"><TextBlock Style="{StaticResource Item}" Text="Animações"/><TextBlock Style="{StaticResource Sub}" TextWrapping="Wrap" TextTrimming="None" Text="desligue para um hub mais seco e rápido em PCs fracos"/></StackPanel>
            <CheckBox x:Name="swCfAnim" Style="{StaticResource Alavanca}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
          </Grid>
          <Border Height="1" Background="{StaticResource Linha}"/>
          <Grid Margin="0,11">
            <StackPanel Margin="0,0,70,0"><TextBlock Style="{StaticResource Item}" Text="Modo economia do hub"/><TextBlock Style="{StaticResource Sub}" TextWrapping="Wrap" TextTrimming="None" Text="atualiza os números a cada 15 s em vez de 5 s (gasta ainda menos)"/></StackPanel>
            <CheckBox x:Name="swCfEco" Style="{StaticResource Alavanca}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
          </Grid>
          <Border Height="1" Background="{StaticResource Linha}"/>
          <Grid Margin="0,11">
            <StackPanel Margin="0,0,70,0"><TextBlock Style="{StaticResource Item}" Text="Dicas nos cartões"/><TextBlock Style="{StaticResource Sub}" TextWrapping="Wrap" TextTrimming="None" Text="mostra a explicação ao passar o mouse"/></StackPanel>
            <CheckBox x:Name="swCfDicas" Style="{StaticResource Alavanca}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
          </Grid>
          <Border Height="1" Background="{StaticResource Linha}"/>
          <Grid Margin="0,11">
            <StackPanel Margin="0,0,70,0"><TextBlock Style="{StaticResource Item}" Text="Explicar antes das funções importantes"/><TextBlock x:Name="stCfAvisos" Style="{StaticResource Sub}" TextWrapping="Wrap" TextTrimming="None" Text="uma janelinha diz o que vai acontecer antes de limpar, instalar ou restaurar"/></StackPanel>
            <CheckBox x:Name="swCfAvisos" Style="{StaticResource Alavanca}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
          </Grid>
        </StackPanel>
      </ContentControl>
      <TextBlock Style="{StaticResource Secao}" Text="Segurança e privacidade"/>
      <ContentControl Style="{StaticResource Card}" Padding="18,12">
        <StackPanel>
          <TextBlock x:Name="stCfInteg" Style="{StaticResource Item}" TextWrapping="Wrap" TextTrimming="None" Text="Conferindo os arquivos do Orbis…"/>
          <TextBlock Style="{StaticResource Sub}" TextWrapping="Wrap" TextTrimming="None" Margin="0,6,0,0" LineHeight="19" Text="O Orbis não tem login e não envia seus dados. Ele só usa a internet quando você pede: atualizações, teste de ping e teste de internet. Também não lê seus documentos, senhas ou conversas. Ele só lê informações do computador (peças, temperatura, uso) e guarda tudo nesta pasta. Se alguém alterar o código, o aviso acima fica laranja."/>
          <TextBlock x:Name="stCfTermos" Style="{StaticResource Sub}" Margin="0,8,0,0" Text=" "/>
        </StackPanel>
      </ContentControl>
      <UniformGrid Columns="3" Margin="0,14,0,0">
        <Button x:Name="btCfTermos" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E8A5 blue 28]]<TextBlock Text="Termos de uso" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btCfGuia" Style="{StaticResource BtnCard}" Margin="0,0,10,10"><StackPanel Orientation="Horizontal">[[ic E897 teal 28]]<TextBlock Text="Como usar" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btCfPasta" Style="{StaticResource BtnCard}" Margin="0,0,0,10"><StackPanel Orientation="Horizontal">[[ic E8B7 orange 28]]<TextBlock Text="Pasta e backups" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btCfPc" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E7F8 indigo 28]]<TextBlock Text="Refazer análise" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btCfInteg" Style="{StaticResource BtnCard}" Margin="0,0,10,0"><StackPanel Orientation="Horizontal">[[ic E72E green 28]]<TextBlock Text="Conferir arquivos" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
        <Button x:Name="btCfRest" Style="{StaticResource BtnCard}" Margin="0,0,0,0"><StackPanel Orientation="Horizontal">[[ic E777 red 28]]<TextBlock Text="Restaurar tudo" Margin="11,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
      </UniformGrid>
      <TextBlock x:Name="stCfVersao" Style="{StaticResource Sub}" HorizontalAlignment="Center" Margin="0,16,0,0" Text="Orbis 1.0"/>
    </StackPanel>
  </Grid>
  </ScrollViewer>
</Window>
'@

    # tema: vem das Configuracoes; a alavanca troca ao vivo
    $ArqTema = Join-Path $PastaBackup 'hub-tema.txt'
    $script:tema = 'ESCURO'
    # cor clara -> cor escura
    $MapaEscuro = [ordered]@{
        '#FFFFFF' = '#16171D'; '#FFFFFE' = '#4A4B55'; '#1D1D1F' = '#F2F2F7'; '#6E6E73' = '#A1A1AA'
        '#EEEEF2' = '#2C2D34'; '#EDEDF2' = '#33343C'; '#E6E8F0' = '#2A2B32'; '#ECEDF2' = '#2A2B32'
        '#E3E3E8' = '#3E3F48'; '#EDF1FF' = '#0C1222'; '#F5F5F7' = '#09090B'; '#E2E4EC' = '#34353D'
        '#0071E3' = '#5B9DFF'; '#D70015' = '#FF6961'; '#C7C7CC' = '#5A5B63'
    }
    $script:reabrir = $true; $script:posAnterior = $null; $script:voltarPara = $null
    # configuracoes do Orbis
    $ArqConfig = Join-Path $PastaBackup 'hub-config.json'
    function Tema-Windows { try { return ((Get-ItemPropertyValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'AppsUseLightTheme' -ErrorAction Stop) -eq 0) } catch { return $true } }
    function Salvar-Config { try { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; $script:cfg | ConvertTo-Json | Set-Content $ArqConfig -Encoding UTF8 } catch { } }
    $script:cfg = [pscustomobject]@{ Abrir = 'PERGUNTAR'; Tema = 'ESCURO'; Logo = $true; Anim = $true; Eco = $false; Dicas = $true; Avisos = $true; Pular = @() }
    try { $lido = Get-Content $ArqConfig -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json; foreach ($p in $lido.PSObject.Properties) { if ($script:cfg.PSObject.Properties[$p.Name]) { $script:cfg.($p.Name) = $p.Value } } } catch { }
    $script:semAnim = $pcSemAceleracao -or -not $script:cfg.Anim
    $script:tema = $(switch ($script:cfg.Tema) { 'CLARO' { 'CLARO' } 'WINDOWS' { if (Tema-Windows) { 'ESCURO' } else { 'CLARO' } } default { 'ESCURO' } })
    while ($script:reabrir) {
    $script:reabrir = $false
    $escuro = ($script:tema -eq 'ESCURO')
    $txt = (Expand-Icones $xamlTxt).Replace('SUBIRHOVER', $subirHover.ToString([Globalization.CultureInfo]::InvariantCulture))
    if ($escuro) { foreach ($k in $MapaEscuro.Keys) { $txt = $txt.Replace($k, $MapaEscuro[$k]) } }
    [xml]$xaml = $txt
    $win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
    if ($script:posAnterior) { $win.WindowStartupLocation = 'Manual'; $win.Left = $script:posAnterior[0]; $win.Top = $script:posAnterior[1] }
    $ui = @{}
    foreach ($n in 'pgInicio', 'pgPreparar', 'pgTarefa', 'pgInicializacao', 'imgIcone', 'stSaudacao', 'trkModo', 'thModo', 'segBasico', 'segAvancado',
                   'stPerfil', 'stTomada', 'stRam', 'stTemp', 'brPerfil', 'brTomada', 'brRam', 'brTemp',
                   'btJogar', 'pnlVigia', 'dotVigia', 'dotPulso', 'stVigia', 'btPararVigia',
                   'trkPerfil', 'thPerfil', 'segDesemp', 'segFresco', 'segNormal', 'pnlAvancado',
                   'stCpu', 'stFans', 'stAcer', 'stVent', 'fvAuto', 'fv50', 'fv70', 'fvMax', 'trkFan', 'thFan', 'txNitro', 'btNitro',
                   'btInicio', 'btGuia', 'btLimpeza', 'btDiag', 'btGpu', 'btRestaurar', 'stMsg', 'btAjuda',
                   'btVoltarP', 'trkPP', 'thPP', 'ppDesemp', 'ppFresco', 'swVent', 'txSwVent', 'stFecharSub', 'swFechar', 'swLaunchers', 'swAjustes', 'swDns',
                   'swPrioridade', 'swTemp', 'swVoltar', 'trkSp', 'thSp', 'spNormal', 'spLeve', 'spFechar', 'btPronto',
                   'tfTitulo', 'tfCarregando', 'tfSpin', 'tfCarregandoTxt', 'tfIcone', 'tfIconeG', 'tfCard', 'tfLista', 'tfBotoes', 'btTfVoltar', 'btTfFechar',
                   'btVoltarI', 'inLista', 'btTema', 'knTema', 'icTema', 'btExtras', 'pgExtras', 'btVoltarE', 'swxAuto', 'swxHist', 'swxCarga', 'swxPonto', 'swxSemInt',
                   'stxCargaSub', 'btxValorant', 'btxPing', 'btxShader', 'btxSaude', 'btxHist', 'btxValRest', 'stxMsg', 'stxResSub', 'trkRes', 'thRes', 'rs720', 'rs960', 'rs768',
                   'trkArea', 'thArea', 'arJogos', 'arTrabalho', 'pnlJogos', 'pnlTrabalho', 'btMeusJogos', 'stMeusJogosSub', 'secVent', 'grdVent', 'btPc',
                   'stTrUpd', 'stTrUpdSub', 'stTrDrv', 'stTrDrvSub', 'stTrDisco', 'brTrDisco', 'stTrLixo', 'stTrLixoSub', 'btFaxina', 'btTrUpd', 'btTrDup', 'btTrNav', 'btTrIni', 'btTrSaude', 'btTrPc',
                   'tfVoltarTxt', 'btTfAcao', 'tfAcaoTxt', 'pgJogos', 'btVoltarJ', 'stJgSub', 'cdValorant', 'imgVal', 'stValDicas', 'jgLista', 'btJgGuia',
                   'pgFaxina', 'btVoltarF', 'fxLista', 'btFxLimpar', 'fxLimparTxt', 'pgDuplicados', 'btVoltarD', 'stDpSub', 'dpLista', 'btDpMover', 'dpMoverTxt',
                   'pgEntrada', 'stVersaoPc', 'enEscolha', 'imgLogoP', 'enAnel', 'stEnDesc', 'stTermos', 'pnlLembrar', 'cbLembrar', 'esAmbos', 'arAmbos', 'pnlAmbos', 'btAmTrab', 'btAmJogar', 'btAmFaxina', 'btAmRaio', 'btAmLigar', 'btAmImpacto', 'btAmMeus', 'btAmUpd', 'btAmIni', 'btAmRest', 'btImpacto', 'btTrModo', 'btTrLigar', 'btTrDns', 'btTrImpacto', 'pgImpacto', 'btVoltarX', 'ipTitulo', 'ipSub', 'ipLista', 'btIpAcao', 'ipAcaoTxt', 'cfAmb', 'btTemaE', 'knTemaE', 'icTemaE', 'esJogos', 'esTrabalho', 'btJgGpu', 'btTrGpu', 'btTrRest', 'pgConfig', 'btVoltarC', 'trkCfArea', 'thCfArea', 'cfPerg', 'cfJog', 'cfTrab', 'trkCfTema', 'thCfTema', 'cfEsc', 'cfCla', 'cfWin', 'swCfAnim', 'swCfEco', 'swCfDicas', 'swCfAvisos', 'stCfAvisos', 'stCfInteg', 'stCfTermos', 'btCfTermos', 'btCfGuia', 'btCfPasta', 'btCfPc', 'btCfInteg', 'btCfRest', 'stCfVersao', 'pnlTermos', 'cbTermos', 'btLerTermos', 'btRaioX', 'btRaioXT', 'btTrGrandes', 'btTrReparar', 'btTrPlacar', 'btTrConfig', 'btPlacar', 'btAquec', 'btConfig', 'pgDrivers', 'btVoltarDr', 'stDrSub', 'drLista', 'btDrInstalar', 'drInstalarTxt', 'tkCpuNome', 'tkCpuNt', 'tkCpuClk', 'tkCpuUso', 'tkCpuTemp', 'tkRamTot', 'tkRamUso', 'tkRamVel', 'tkRamCanal', 'tkGpu', 'tkGpuDrv', 'tkGpuDed', 'tkTela', 'tkWin', 'tkUptime', 'tkProc', 'tkDisco', 'tkFans') { $ui[$n] = $win.FindName($n) }
    # alavanca sol/lua: posicao inicial vem depois

    if (Test-Path $ArqIcone) {
        try {
            $dec = New-Object Windows.Media.Imaging.IconBitmapDecoder ([Uri]$ArqIcone), 'None', 'OnLoad'
            $frames = @($dec.Frames | Sort-Object { $_.PixelWidth })
            $win.Icon = $frames[-1]
            $ui.imgIcone.Source = ($frames | Where-Object { $_.PixelWidth -ge 96 } | Select-Object -First 1)
            $png = Join-Path $PastaKit ($(if ($escuro) { 'app\logo\logo-escuro.png' } else { 'app\logo\logo-claro.png' }))
            if (-not $script:cacheLogo) { $script:cacheLogo = @{} }
        if (-not $script:cacheLogo[$png] -and (Test-Path $png)) { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = [Uri]$png; $bi.EndInit(); $bi.Freeze(); $script:cacheLogo[$png] = $bi }
        if ($script:cacheLogo[$png]) { $bi = $script:cacheLogo[$png]; $ui.imgLogoP.Source = $bi; $ui.imgIcone.Source = $bi } else { $ui.imgLogoP.Source = $frames[-1] }
        } catch { }
    }
    $hora = (Get-Date).Hour
    $ui.stSaudacao.Text = $(if ($hora -lt 5) { 'Boa madrugada' } elseif ($hora -lt 12) { 'Bom dia' } elseif ($hora -lt 18) { 'Boa tarde' } else { 'Boa noite' }) + '  ·  '

    # barra de titulo da mesma cor do fundo
    $win.Add_SourceInitialized({
        try {
            $h = (New-Object System.Windows.Interop.WindowInteropHelper $win).Handle
            $c = $(if ($escuro) { 0x002C1C1A } else { 0x00FFF1ED })
            $esc = $(if ($escuro) { 1 } else { 0 })
            [void][OtimizadorNativo]::DwmSetWindowAttribute($h, 20, [ref]$esc, 4)
            [void][OtimizadorNativo]::DwmSetWindowAttribute($h, 35, [ref]$c, 4)
            [void][OtimizadorNativo]::DwmSetWindowAttribute($h, 34, [ref]$c, 4)
        } catch { }
    })

    # cores e animacoes
    $cor = { param($hex) $b = New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($hex)); $b.Freeze(); $b }
    if ($escuro) { $pretoTxt = & $cor '#F2F2F7'; $verde = & $cor '#30D158'; $laranja = & $cor '#FF9F0A'; $vermelho = & $cor '#FF6961' }
    else { $pretoTxt = & $cor '#1D1D1F'; $verde = & $cor '#248A3D'; $laranja = & $cor '#C93400'; $vermelho = & $cor '#D70015' }
    $cinza = & $cor '#8E8E93'; $verdeDot = & $cor '#34C759'
    $barVerde = & $cor '#34C759'; $barLaranja = & $cor '#FF9500'; $barVermelho = & $cor '#FF3B30'; $barAzul = & $cor '#3B7BFF'
    $suave = New-Object Windows.Media.Animation.CubicEase; $suave.EasingMode = 'EaseOut'; $suave.Freeze()
    $mola = New-Object Windows.Media.Animation.BackEase; $mola.EasingMode = 'EaseOut'; $mola.Amplitude = 0.45; $mola.Freeze()
    $propOp = [Windows.UIElement]::OpacityProperty
    $propX = [Windows.Media.TranslateTransform]::XProperty
    $propY = [Windows.Media.TranslateTransform]::YProperty
    $propSX = [Windows.Media.ScaleTransform]::ScaleXProperty
    $propSY = [Windows.Media.ScaleTransform]::ScaleYProperty
    function Degrade([string]$a, [string]$b) {
        $g = New-Object Windows.Media.LinearGradientBrush ([Windows.Media.ColorConverter]::ConvertFromString($a)), ([Windows.Media.ColorConverter]::ConvertFromString($b)), 90.0
        $g.Freeze(); $g
    }

    function Animar($alvo, $prop, [double]$para, [int]$ms, [int]$atraso = 0, $ease = $suave) {
        if ($script:semAnim) { $ms = 1; $atraso = 0 }
        $a = New-Object Windows.Media.Animation.DoubleAnimation($para, (New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($ms))))
        $a.EasingFunction = $ease
        if ($atraso -gt 0) { $a.BeginTime = [TimeSpan]::FromMilliseconds($atraso) }
        $alvo.BeginAnimation($prop, $a)
    }
    # Entrada em cascata: cada bloco aparece e sobe, um depois do outro
    function Animar-Entrada($painel, [int]$passo = 55, [int]$inicio = 0) {
        $i = 0
        foreach ($c in $painel.Children) {
            if ($c.Visibility -ne 'Visible') { continue }
            $c.BeginAnimation($propOp, $null); $c.Opacity = 0
            $tt = New-Object Windows.Media.TranslateTransform 0, 22
            $c.RenderTransform = $tt
            Animar $c $propOp 1 420 ($inicio + $i * $passo)
            Animar $tt $propY 0 560 ($inicio + $i * $passo)
            $i++
        }
    }
    $script:barras = @{}
    function Barra([string]$nome, [double]$frac, $pincel) {
        $b = $ui[$nome]
        if ($pincel -and -not [object]::ReferenceEquals($b.Background, $pincel)) { $b.Background = $pincel }
        $frac = [Math]::Max(0.02, [Math]::Min(1, $frac))
        if ($script:barras.ContainsKey($nome) -and [Math]::Abs($script:barras[$nome] - $frac) -lt 0.015) { return }
        $script:barras[$nome] = $frac
        Animar $b.RenderTransform $propSX $frac 700
    }
    function Mover-Pilula($pilula, $trilho, [int]$idx, [int]$n, [bool]$anim) {
        $w = $trilho.ActualWidth / $n
        if ($w -le 0) { return }
        $pilula.Width = $w
        $x = [Math]::Round($w * $idx)
        $tt = $pilula.RenderTransform
        if ($anim -and $pilula.Opacity -gt 0) { Animar $tt $propX $x 300 }
        else { $tt.BeginAnimation($propX, $null); $tt.X = $x }
        if ($pilula.Opacity -lt 1) { Animar $pilula $propOp 1 220 }
    }
    function Marcar-Perfil([string]$p, [bool]$anim = $true) {
        $i = switch ($p) { 'DESEMPENHO' { 0 } 'FRESCO' { 1 } default { 2 } }
        Mover-Pilula $ui.thPerfil $ui.trkPerfil $i 3 $anim
    }
    $msgTimer = New-Object System.Windows.Threading.DispatcherTimer
    $msgTimer.Interval = [TimeSpan]::FromSeconds(7)
    $msgTimer.Add_Tick({ $msgTimer.Stop(); Animar $ui.stMsg $propOp 0 400 })
    function Mostrar-Msg([string]$t) {
        $ui.stMsg.Text = $t; if ($t -ne 'Aplicando…') { Log-Teste ('   mensagem: ' + $t) }
        $ui.stMsg.BeginAnimation($propOp, $null); $ui.stMsg.Opacity = 0
        Animar $ui.stMsg $propOp 1 250
        $msgTimer.Stop(); $msgTimer.Start()
    }
    # Janelinha "Antes de começar"
    function Selo-Risco([string]$nivel) {
        $c = [Windows.Media.ColorConverter]::ConvertFromString($(switch ($nivel) { 'baixo' { '#30B455' } 'alto' { '#FF453A' } default { '#FF9500' } }))
        $b = New-Object Windows.Controls.Border; $b.CornerRadius = 9; $b.Padding = '9,2,9,3'; $b.VerticalAlignment = 'Center'
        $b.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(45, $c.R, $c.G, $c.B))
        $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Risco ' + $nivel; $t.FontSize = 11.5; $t.FontWeight = 'SemiBold'; $t.Foreground = New-Object Windows.Media.SolidColorBrush $c
        $b.Child = $t; $b
    }
    function Perguntar-Antes([string]$chave, [string]$titulo, [string]$faz, [string]$naoMexe, [string]$nota, [string]$botao = 'Continuar', [switch]$Sempre, $Risco = $null) {
        if ($Sempre) { } elseif (-not $script:cfg.Avisos -or (@($script:cfg.Pular) -contains $chave)) { return $true }
        $esc = $script:tema -eq 'ESCURO'
        $cor = { param($c) (New-Object Windows.Media.BrushConverter).ConvertFromString($c) }
        $fundo = & $cor $(if ($esc) { '#1C1C1E' } else { '#FFFFFF' }); $txt = & $cor $(if ($esc) { '#F5F5F7' } else { '#1D1D1F' })
        $cinzaD = & $cor $(if ($esc) { '#A1A1A6' } else { '#6E6E73' }); $caixa = & $cor $(if ($esc) { '#2C2C2E' } else { '#F2F3F7' })
        $azulD = & $cor '#2878FF'
        $d = New-Object Windows.Window
        $d.Owner = $win; $d.WindowStartupLocation = 'CenterOwner'; $d.WindowStyle = 'None'; $d.ResizeMode = 'NoResize'
        $d.SizeToContent = 'Height'; $d.Width = 440; $d.Background = $fundo; $d.ShowInTaskbar = $false
        $d.FontFamily = 'Segoe UI'; $d.UseLayoutRounding = $true
        [Windows.Media.TextOptions]::SetTextFormattingMode($d, 'Ideal')
        $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '26,22,26,20'
        $h = New-Object Windows.Controls.TextBlock; $h.Text = $titulo; $h.FontSize = 19; $h.FontWeight = 'SemiBold'; $h.Foreground = $txt
        [void]$sp.Children.Add($h)
        $linha = {
            param($ico, $corIco, $texto)
            if (-not $texto) { return }
            $g = New-Object Windows.Controls.Grid; $g.Margin = '0,12,0,0'
            $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = [Windows.GridLength]::Auto; [void]$g.ColumnDefinitions.Add($c1); [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
            $i = New-Object Windows.Controls.TextBlock; $i.Text = [string][char][Convert]::ToInt32($ico, 16); $i.FontFamily = $win.Resources['Icones']; $i.FontSize = 15; $i.Foreground = (& $cor $corIco); $i.Margin = '0,2,12,0'
            $b = New-Object Windows.Controls.TextBlock; $b.Text = $texto; $b.TextWrapping = 'Wrap'; $b.FontSize = 13.5; $b.LineHeight = 20; $b.Foreground = $txt
            [Windows.Controls.Grid]::SetColumn($b, 1); [void]$g.Children.Add($i); [void]$g.Children.Add($b); [void]$sp.Children.Add($g)
        }
        if ($Risco) {
            $pn = Selo-Risco $Risco.Nivel; $pn.HorizontalAlignment = 'Left'; $pn.Margin = '0,10,0,2'; [void]$sp.Children.Add($pn)
            & $linha 'E73E' '#30D158' ('Benefício: ' + $Risco.Ganho + '.')
            & $linha 'E7BA' '#FF9F0A' ('Malefício: ' + $Risco.Risco + '.')
            & $linha 'EA39' '#FF453A' ('No pior caso: ' + $Risco.Pior + '.')
        } else {
            & $linha 'E946' '#2878FF' $faz
            & $linha 'E73E' '#30D158' $naoMexe
        }
        if ($nota) {
            $bx = New-Object Windows.Controls.Border; $bx.Background = $caixa; $bx.CornerRadius = 12; $bx.Padding = '14,10'; $bx.Margin = '0,16,0,0'
            $nt = New-Object Windows.Controls.TextBlock; $nt.Text = $nota; $nt.TextWrapping = 'Wrap'; $nt.FontSize = 12.5; $nt.LineHeight = 18; $nt.Foreground = $cinzaD
            $bx.Child = $nt; [void]$sp.Children.Add($bx)
        }
        $rod = New-Object Windows.Controls.Grid; $rod.Margin = '0,20,0,0'
        [void]$rod.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition)); foreach ($k in 1, 2) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = [Windows.GridLength]::Auto; [void]$rod.ColumnDefinitions.Add($cd) }
        $cb = New-Object Windows.Controls.CheckBox; $cb.Content = 'Não perguntar de novo'; $cb.Foreground = $cinzaD; $cb.FontSize = 12.5; $cb.VerticalAlignment = 'Center'; $cb.Cursor = 'Hand'
        if ($Sempre) { $cb.Visibility = 'Collapsed' }
        $mkBt = {
            param($texto, $prim)
            $bt = New-Object Windows.Controls.Button; $bt.Cursor = 'Hand'; $bt.Margin = '8,0,0,0'
            $tpl = '<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" TargetType="Button"><Border x:Name="b" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" CornerRadius="10" Padding="18,9" Background="{TemplateBinding Background}"><ContentPresenter HorizontalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.7"/></Trigger></ControlTemplate.Triggers></ControlTemplate>'
            $bt.Template = [Windows.Markup.XamlReader]::Parse($tpl)
            $bt.Background = $(if ($prim) { $azulD } else { $caixa })
            $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $texto; $tb.FontSize = 13.5; $tb.FontWeight = 'SemiBold'; $tb.Foreground = $(if ($prim) { [Windows.Media.Brushes]::White } else { $txt }); $bt.Content = $tb
            $bt
        }
        $nao = & $mkBt 'Agora não' $false; $sim = & $mkBt $botao $true
        [Windows.Controls.Grid]::SetColumn($nao, 1); [Windows.Controls.Grid]::SetColumn($sim, 2)
        [void]$rod.Children.Add($cb); [void]$rod.Children.Add($nao); [void]$rod.Children.Add($sim); [void]$sp.Children.Add($rod)
        $bd = New-Object Windows.Controls.Border; $bd.Background = $fundo; $bd.BorderThickness = 1; $bd.BorderBrush = (& $cor $(if ($esc) { '#3A3A3C' } else { '#D9DAE0' })); $bd.Child = $sp
        $d.Content = $bd
        $script:respAviso = $false
        $sim.Add_Click({ $script:respAviso = $true; $d.Close() }.GetNewClosure())
        $nao.Add_Click({ $d.Close() }.GetNewClosure())
        $d.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $s.Close() } })
        $d.Add_MouseLeftButtonDown({ param($s, $e) try { $s.DragMove() } catch { } })
        $d.Add_SourceInitialized({ param($s, $e) try { $hw = (New-Object System.Windows.Interop.WindowInteropHelper $s).Handle; $v = 2; [void][OtimizadorNativo]::DwmSetWindowAttribute($hw, 33, [ref]$v, 4) } catch { } })
        $d.Opacity = 0; $d.Add_ContentRendered({ param($s, $e) Animar $s ([Windows.Window]::OpacityProperty) 1 160 })
        [void]$d.ShowDialog()
        if ($script:respAviso -and $cb.IsChecked) { $script:cfg.Pular = @(@($script:cfg.Pular) + $chave | Select-Object -Unique); Salvar-Config }
        return $script:respAviso
    }
    function Ajustar-Posicao {
        try {
            $win.UpdateLayout(); $wa = [System.Windows.SystemParameters]::WorkArea
            if ($win.IsLoaded -and ($win.Top + $win.ActualHeight) -gt $wa.Bottom) { $win.Top = [Math]::Max($wa.Top, $wa.Bottom - $win.ActualHeight) }
        } catch { }
    }
    function Novo-Icone([string]$g, [string]$c, [int]$s) {
        $x = (Expand-Icones "[[ic $g $c $s]]").Replace('<Border ', '<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" ')
        [Windows.Markup.XamlReader]::Parse($x)
    }
    $script:pagina = 'pgInicio'
    function Ir-Para([string]$nome) {
        Log-Teste ('tela: ' + ($nome -replace '^pg', ''))
        foreach ($p in 'pgEntrada', 'pgInicio', 'pgPreparar', 'pgTarefa', 'pgInicializacao', 'pgExtras', 'pgJogos', 'pgFaxina', 'pgDuplicados', 'pgDrivers', 'pgConfig', 'pgImpacto') { $ui[$p].Visibility = $(if ($p -eq $nome) { 'Visible' } else { 'Collapsed' }) }
        $script:pagina = $nome
        if ($script:temaPag[$nome] -ne $script:escuroAgora) { Recolorir $ui[$nome]; $script:temaPag[$nome] = $script:escuroAgora }
        Animar-Entrada $ui[$nome] 45
        Ajustar-Posicao
    }
    # bolinha do vigia "respirando"
    $pulso = New-Object Windows.Media.Animation.DoubleAnimation(0.6, 1.75, (New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(1600))))
    $pulso.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    $pulsoOp = New-Object Windows.Media.Animation.DoubleAnimation(0.45, 0, (New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(1600))))
    $pulsoOp.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    # pulso suave a 20 quadros/s e PARADO quando o hub esta atras do jogo ou minimizado
    [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($pulso, 20)
    [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($pulsoOp, 20)
    $script:pulsando = $false; $script:querPulso = $false
    function Pulso([bool]$ligar) {
        $script:querPulso = $ligar
        $ligar = $ligar -and $win.IsActive -and $win.WindowState -ne 'Minimized'
        if ($ligar -eq $script:pulsando) { return }
        $script:pulsando = $ligar
        $st = $ui.dotPulso.RenderTransform
        if ($ligar) { $st.BeginAnimation($propSX, $pulso); $st.BeginAnimation($propSY, $pulso); $ui.dotPulso.BeginAnimation($propOp, $pulsoOp) }
        else { $st.BeginAnimation($propSX, $null); $st.BeginAnimation($propSY, $null); $ui.dotPulso.BeginAnimation($propOp, $null); $ui.dotPulso.Opacity = 0 }
    }

    $win.Add_Activated({ Pulso $script:querPulso })
    $win.Add_Deactivated({ Pulso $script:querPulso })
    $win.Add_StateChanged({ Pulso $script:querPulso })

    # thread de fundo para status e acoes rapidas
    $bg = [powershell]::Create()
    $bg.Runspace = [runspacefactory]::CreateRunspace()
    $bg.Runspace.Open()
    $fila = New-Object System.Collections.Queue
    $script:job = $null; $script:jobFim = $null; $script:statusNaFila = $false

    $poll = New-Object System.Windows.Threading.DispatcherTimer
    $poll.Interval = [TimeSpan]::FromMilliseconds(80)
    $poll.Add_Tick({
        if ($script:job) {
            if (-not $script:job.IsCompleted) { return }
            $res = $null
            try { $res = $bg.EndInvoke($script:job) } catch { Log-Erro 'segundo plano' $_ }
            if ($script:modoTeste -and $bg.Streams.Error.Count) { Log-Erro 'segundo plano' @($bg.Streams.Error) }
            $bg.Streams.ClearStreams()
            $f = $script:jobFim; $script:job = $null; $script:jobFim = $null
            if ($f) { try { & $f $res } catch { Log-Erro 'tela' $_ } }
        }
        if ($fila.Count -gt 0) {
            $it = $fila.Dequeue()
            $bg.Commands.Clear()
            [void]$bg.AddScript($it.C)
            if ($null -ne $it.A) { [void]$bg.AddArgument($it.A) }
            $script:jobFim = $it.F
            $script:job = $bg.BeginInvoke()
        } elseif (-not $script:job) { $poll.Stop() }
    })
    function Enfileirar([string]$codigo, $arg, [scriptblock]$fim) {
        $fila.Enqueue(@{ C = $codigo; A = $arg; F = $fim })
        if (-not $poll.IsEnabled) { $poll.Start() }
    }
    Enfileirar (". '" + (Join-Path $PastaScripts 'comum.ps1').Replace("'", "''") + "'; Add-Type -AssemblyName System.Windows.Forms") $null $null
    Enfileirar @'
$d = Join-Path ([Environment]::GetFolderPath('Desktop')) 'OtimizadorFortnite'
if ((Test-Path $d) -and -not (Get-ChildItem $d -Force -Recurse -ErrorAction SilentlyContinue)) { Remove-Item $d -Force -ErrorAction SilentlyContinue }
'@ $null $null

    $coleta = @'
param($av)
$r = @{}
try { $r.Perfil = Get-PerfilAtual } catch { }
try { $p = [System.Windows.Forms.SystemInformation]::PowerStatus; $r.Tomada = ([string]$p.PowerLineStatus -eq 'Online'); $r.Bat = [int]($p.BatteryLifePercent * 100) } catch { }
try { $os = Get-CimInstance Win32_OperatingSystem -Property FreePhysicalMemory, TotalVisibleMemorySize; $r.Livre = $os.FreePhysicalMemory / 1MB; $r.Total = $os.TotalVisibleMemorySize / 1MB } catch { }
$ac = $null; try { $ac = Get-AcerStatus } catch { }
$t = $null
if ($ac -and $ac.TempCPU) { $t = $ac.TempCPU } else { try { $z = @(Get-TempZonas); if ($z.Count) { $t = ($z | Measure-Object -Maximum).Maximum } } catch { } }
$r.Temp = $t
try { $r.Vigia = Get-VigiaEstado } catch { }
if ($av) {
    try {
        $pi = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'"
        $r.Cpu = ('{0}%  ·  {1:N1} GHz' -f [int]$pi.PercentProcessorUtility, ($pi.ProcessorFrequency * $pi.PercentProcessorPerformance / 100000))
        $r.CpuUso = [int]$pi.PercentProcessorUtility; $r.Ghz = $pi.ProcessorFrequency * $pi.PercentProcessorPerformance / 100000
    } catch { }
    try { $r.Proc = @(Get-Process).Count } catch { }
    try { $r.UpMin = [int]((Get-Date) - (Get-CimInstance Win32_OperatingSystem -Property LastBootUpTime).LastBootUpTime).TotalMinutes } catch { }
    $r.Ac = $ac
}
$r
'@

    function Duracao([int]$min) { if ($min -ge 60) { '{0}h{1:00}' -f [int][Math]::Floor($min / 60), ($min % 60) } else { '{0} min' -f $min } }
    $script:primeiraVez = $true
    $aplicar = {
        param($res)
        if (-not $res -or $res.Count -eq 0) { return }
        $r = $res[$res.Count - 1]
        if ($r -isnot [hashtable]) { return }
        if ($r.Perfil) {
            $ui.stPerfil.Text = switch ($r.Perfil) { 'DESEMPENHO' { 'Desempenho' } 'FRESCO' { 'Fresco' } default { 'Normal' } }
            switch ($r.Perfil) { 'DESEMPENHO' { Barra 'brPerfil' 1 $barLaranja } 'FRESCO' { Barra 'brPerfil' 0.62 $barAzul } default { Barra 'brPerfil' 0.3 $barVerde } }
            Marcar-Perfil $r.Perfil (-not $script:primeiraVez)
            $script:perfilAtual = $r.Perfil
        }
        if ($null -ne $r.Tomada) {
            if ($r.Tomada) { $ui.stTomada.Text = 'Na tomada'; $ui.stTomada.Foreground = $verde }
            else { $ui.stTomada.Text = ('Bateria ' + $r.Bat + '%'); $ui.stTomada.Foreground = $vermelho }
            if ($r.Bat -ge 0 -and $r.Bat -le 100) { Barra 'brTomada' ($r.Bat / 100) $(if ($r.Bat -lt 25) { $barVermelho } else { $barVerde }) }
        }
        if ($r.Livre) {
            $ui.stRam.Text = ('{0:N1} GB' -f $r.Livre); $ui.stRam.Foreground = if ($r.Livre -lt 4) { $laranja } else { $pretoTxt }
            if ($r.Total) { Barra 'brRam' (1 - $r.Livre / $r.Total) $null }
        }
        if ($r.Temp) {
            $ui.stTemp.Text = ('{0:N0} °C' -f $r.Temp)
            $ui.stTemp.Foreground = if ($r.Temp -ge 92) { $vermelho } elseif ($r.Temp -ge 85) { $laranja } else { $pretoTxt }
            Barra 'brTemp' ($r.Temp / 100) $(if ($r.Temp -ge 90) { $barVermelho } elseif ($r.Temp -ge 75) { $barLaranja } else { $barVerde })
        }
        if ($script:modoHub -eq 'AVANCADO') {
            if ($null -ne $r.Ghz) { $ui.tkCpuClk.Text = ('{0:N2} GHz' -f $r.Ghz) }
            if ($null -ne $r.CpuUso) { $ui.tkCpuUso.Text = ('{0} %' -f $r.CpuUso) }
            if ($r.Temp) { $ui.tkCpuTemp.Text = ('{0:N0} °C' -f $r.Temp) }
            if ($r.Total) { $u = $r.Total - $r.Livre; $ui.tkRamUso.Text = ('{0:N1} / {1:N1} GB ({2:N0}%)' -f $u, $r.Total, ($u / $r.Total * 100)) }
            if ($r.Proc) { $ui.tkProc.Text = [string]$r.Proc }
            if ($r.UpMin) { $ui.tkUptime.Text = $(if ($r.UpMin -ge 1440) { '{0}d {1}h' -f [int][Math]::Floor($r.UpMin / 1440), [int][Math]::Floor(($r.UpMin % 1440) / 60) } else { Duracao $r.UpMin }) }
            if ($r.Ac -and $null -ne $r.Ac.RpmCPU) { $ui.tkFans.Text = ('{0} · {1} rpm' -f $r.Ac.RpmCPU, $r.Ac.RpmGPU) } elseif ($ui.tkFans.Text -eq '—') { $ui.tkFans.Text = 'não disponível' }
        }
        # linha do vigia
        $v = $r.Vigia; $mostrar = $false; $vivo = $false
        if ($v -and $v.Vivo) {
            $mostrar = $true; $vivo = $true; $ui.dotVigia.Fill = $verdeDot; $ui.btPararVigia.Visibility = 'Visible'
            if ($v.Jogo) {
                $min = 0; try { $min = [int]((Get-Date) - [datetime]$v.InicioJogo).TotalMinutes } catch { }
                $ui.stVigia.Text = ('Jogando {0}  ·  {1}  ·  máx {2} °C' -f $v.Jogo, (Duracao $min), $v.TempMax)
            } elseif ($v.Espera -and -not $v.Preparado) {
                $ui.stVigia.Text = 'Automático ligado  ·  esperando um jogo abrir' + $(if ($v.Ultima) { '  ·  última: ' + $v.Ultima } else { '' })
            } else { $ui.stVigia.Text = 'Vigia ligado  ·  esperando o jogo abrir' }
        } elseif ($v -and $v.Jogo -and $v.Fim) {
            $h = 99; try { $h = ((Get-Date) - [datetime]$v.Fim).TotalHours } catch { }
            if ($h -lt 12) {
                $mostrar = $true; $ui.dotVigia.Fill = $cinza; $ui.btPararVigia.Visibility = 'Collapsed'
                $ui.stVigia.Text = ('Última partida: {0}  ·  {1}  ·  máx {2} °C' -f $v.Jogo, (Duracao ([int]$v.Minutos)), $v.TempMax)
            }
        }
        Pulso $vivo
        $novaVis = $(if ($mostrar) { 'Visible' } else { 'Collapsed' })
        if ($ui.pnlVigia.Visibility -ne $novaVis) {
            $ui.pnlVigia.Visibility = $novaVis
            if ($mostrar) { $ui.pnlVigia.Opacity = 0; Animar $ui.pnlVigia $propOp 1 300 }
        }
        if ($r.ContainsKey('Cpu') -or $r.ContainsKey('Ac')) {
            if ($r.Cpu) { $ui.stCpu.Text = $r.Cpu }
            $ac = $r.Ac
            if ($ac) {
                $ui.stFans.Text = ('{0} · {1}' -f $ac.RpmCPU, $ac.RpmGPU)
                $ui.stAcer.Text = $(if ($ac.Modo) { $ac.Modo } else { '—' })
                $ui.stVent.Text = $(if ($ac.Ventoinha -eq 'Maximo') { 'Máximo' } elseif ($ac.Ventoinha -eq 'Personalizado') { 'Nível fixo' } elseif ($ac.Ventoinha) { $ac.Ventoinha } else { '—' }); if ($script:fanTipo -eq 'Acer' -and $ac.Ventoinha -and $script:fanVisto -ne $ac.Ventoinha) { Marcar-Fan $ac.Ventoinha ($null -ne $script:fanVisto); $script:fanVisto = $ac.Ventoinha }
            } else { $ui.stAcer.Text = 'indisponível' }
        }
        if ($script:primeiraVez) {
            $script:primeiraVez = $false
            foreach ($k in 'stPerfil', 'stTomada', 'stRam', 'stTemp', 'stCpu', 'stFans', 'stAcer', 'stVent') {
                $ui[$k].Opacity = 0; Animar $ui[$k] $propOp 1 400
            }
        }
    }
    function Atualizar {
        if ($script:statusNaFila) { return }
        $script:statusNaFila = $true
        Enfileirar $coleta ($script:modoHub -eq 'AVANCADO') { param($res) $script:statusNaFila = $false; & $aplicar $res }
    }
    function Registrar-Acao($res) {
        $deu = ($res -and $res.Count -and $res[$res.Count - 1] -eq $true)
        if ($deu) { $script:tst.Ok++ } else { $script:tst.Falha++ }
        Log-Teste ('   ' + $(if ($deu) { '[OK]' } else { '[FALHOU]' }) + ' ação: ' + $script:acaoTeste)
        Enfileirar 'Get-EstadoTeste' $null { param($r) Log-Teste ('      estado depois: ' + [string]@($r)[-1]) }
    }    function Executar-Acao([string]$codigo, [string]$ok, [string]$falha) {
        $script:acaoTeste = $codigo
        Mostrar-Msg 'Aplicando…'
        $fim = [scriptblock]::Create("param(`$res) $(if ($script:modoTeste) { 'Registrar-Acao $res; ' })if (`$res -and `$res.Count -and `$res[`$res.Count-1] -eq `$true) { Mostrar-Msg '$($ok.Replace("'","''"))' } else { Mostrar-Msg '$($falha.Replace("'","''"))' }; Atualizar")
        Enfileirar $codigo $null $fim
    }

    # tarefas longas
    $script:tarefa = $null
    $tarefaTimer = New-Object System.Windows.Threading.DispatcherTimer
    $tarefaTimer.Interval = [TimeSpan]::FromMilliseconds(150)
    $tarefaTimer.Add_Tick({
        $t = $script:tarefa
        if (-not $t -or -not $t.H.IsCompleted) { return }
        $tarefaTimer.Stop()
        $res = $null
        try { $res = $t.PS.EndInvoke($t.H) } catch { Log-Erro $ui.tfTitulo.Text $_ }
        if ($script:modoTeste) { try { if ($t.PS.Streams.Error.Count) { Log-Erro $ui.tfTitulo.Text @($t.PS.Streams.Error) } } catch { } }
        try { $t.PS.Runspace.Dispose(); $t.PS.Dispose() } catch { }
        $script:tarefa = $null
        $ui.tfSpin.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
        try { & $t.Fim $res } catch { Log-Erro $ui.tfTitulo.Text $_; Mostrar-Resultado @([pscustomobject]@{ T = ('Algo deu errado: ' + $_.Exception.Message); S = 'aviso' }) 'Tente de novo.' $false }
    })
    function Rodar-Tarefa([string]$titulo, [string]$carregando, [string]$codigo, $arg, [scriptblock]$fim) {
        if ($script:tarefa) { return }
        $script:inicioTarefa = Get-Date; Log-Teste ('   começou: ' + $titulo)
        $ui.tfTitulo.Text = $titulo; $ui.tfCarregandoTxt.Text = $carregando
        $ui.tfCarregando.Visibility = 'Visible'; $ui.tfIcone.Visibility = 'Collapsed'
        $ui.tfCard.Visibility = 'Collapsed'; $ui.tfLista.Children.Clear()
        $ui.tfBotoes.Visibility = 'Collapsed'; $ui.btTfAcao.Visibility = 'Collapsed'; $ui.tfVoltarTxt.Text = 'Voltar ao início'; $script:acaoTf = $null
        Ir-Para 'pgTarefa'
        $giro = New-Object Windows.Media.Animation.DoubleAnimation(0, 360, (New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(850))))
        $giro.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $ui.tfSpin.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $giro)
        $ps = [powershell]::Create()
        $ps.Runspace = [runspacefactory]::CreateRunspace(); $ps.Runspace.ApartmentState = 'STA'; $ps.Runspace.Open()
        [void]$ps.AddScript($codigo); if ($null -ne $arg) { [void]$ps.AddArgument($arg) }
        $script:tarefa = @{ PS = $ps; H = $ps.BeginInvoke(); Fim = $fim }
        $tarefaTimer.Start()
    }
    function Mostrar-Resultado($itens, [string]$final, [bool]$botaoFechar) {
        if ($script:modoTeste) { $seg = $(if ($script:inicioTarefa) { [int]((Get-Date) - $script:inicioTarefa).TotalSeconds } else { 0 }); $av = @($itens | Where-Object { $_ -and $_.S -eq 'aviso' }).Count; if ($av) { $script:tst.Falha++ } else { $script:tst.Ok++ }; Log-Teste ('   ' + $(if ($av) { '[COM AVISO]' } else { '[OK]' }) + ' "' + $ui.tfTitulo.Text + '" (' + $seg + ' s):'); foreach ($it in @($itens)) { if ($it) { Log-Teste ('      ' + $(if ($it.S -eq 'aviso') { '[!] ' } else { '' }) + $it.T) } } }
        $temAviso = @($itens | Where-Object { $_ -and $_.S -eq 'aviso' }).Count -gt 0
        # icone grande: check verde que "salta"
        $ui.tfCarregando.Visibility = 'Collapsed'
        $ui.tfIcone.Background = $(if ($temAviso) { Degrade '#FFB340' '#FF8A00' } else { Degrade '#4CD964' '#22A447' })
        $ui.tfIconeG.Text = $(if ($temAviso) { [string][char]0xE7BA } else { [string][char]0xE73E })
        $ui.tfIcone.Visibility = 'Visible'
        $sc = $ui.tfIcone.RenderTransform
        $sc.BeginAnimation($propSX, $null); $sc.BeginAnimation($propSY, $null); $sc.ScaleX = 0.3; $sc.ScaleY = 0.3
        Animar $sc $propSX 1 560 0 $mola; Animar $sc $propSY 1 560 0 $mola
        $ui.tfCarregandoTxt.Text = $final
        $ui.tfLista.Children.Clear()
        $i = 0
        foreach ($it in @($itens)) {
            if (-not $it -or -not $it.T) { continue }
            if ($i -gt 0) { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Margin = '36,0,0,0'; $ln.Background = $win.Resources['Linha']; [void]$ui.tfLista.Children.Add($ln) }
            $g = New-Object Windows.Controls.Grid
            $g.Margin = '0,8,0,8'
            [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = [Windows.GridLength]::Auto }))
            [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
            $ic = switch ($it.S) { 'aviso' { Novo-Icone 'E7BA' 'orange' 24 } 'info' { Novo-Icone 'E946' 'gray' 24 } default { Novo-Icone 'E73E' 'green' 24 } }
            $tx = New-Object Windows.Controls.TextBlock
            $tx.Text = $it.T; $tx.FontSize = 14; $tx.Foreground = $pretoTxt; $tx.TextWrapping = 'Wrap'; $tx.Margin = '12,0,0,0'; $tx.VerticalAlignment = 'Center'
            [Windows.Controls.Grid]::SetColumn($tx, 1)
            [void]$g.Children.Add($ic); [void]$g.Children.Add($tx)
            $g.Opacity = 0; $tt = New-Object Windows.Media.TranslateTransform 0, 12; $g.RenderTransform = $tt
            [void]$ui.tfLista.Children.Add($g)
            $pa = $(if ($itens.Count -gt 7) { 30 } else { 70 }); Animar $g $propOp 1 300 (100 + $i * $pa); Animar $tt $propY 0 380 (100 + $i * $pa)
            $i++
        }
        $ui.tfCard.Visibility = $(if ($i -gt 0) { 'Visible' } else { 'Collapsed' })
        if ($i -gt 0) { $ui.tfCard.Opacity = 0; Animar $ui.tfCard $propOp 1 260 }
        $ui.btTfFechar.Visibility = $(if ($botaoFechar) { 'Visible' } else { 'Collapsed' })
        $ui.tfBotoes.Columns = 1 + [int]$botaoFechar + [int]($ui.btTfAcao.Visibility -eq 'Visible')
        $ui.tfBotoes.Visibility = 'Visible'; $ui.tfBotoes.Opacity = 0; Animar $ui.tfBotoes $propOp 1 400 (220 + $i * 80)
        Ajustar-Posicao
    }
    # Roda um script antigo do kit sem janela e mostra as linhas importantes
    function Rodar-Script([string]$titulo, [string]$carregando, [string]$arq, [string]$final, [string]$abrirDepois) {
        $cod = "param(`$a) `$global:KitAuto = `$true; & `$a *>&1 | ForEach-Object { [string]`$_ }"
        if ($arq -like '*restaurar*') { $cod = "param(`$a) `$global:KitAuto = `$true; . '" + (Join-Path $PastaScripts 'comum.ps1').Replace("'", "''") + "'; Stop-Vigia -Restaurar; & `$a *>&1 | ForEach-Object { [string]`$_ }" }
        $fim = [scriptblock]::Create(@"
param(`$res)
`$itens = @()
foreach (`$l in @(`$res)) {
    `$s = ([string]`$l).Trim()
    if (-not `$s -or `$s -match '^(=|-{3}|\[\d|\(|Pronto|Escolha)' -or `$s.Length -lt 4) { continue }
    `$st = if (`$s -match 'ERRO|ATEN[CÇ][AÃ]O|N[aã]o consegui|pendente|falhou') { 'aviso' } elseif (`$s -match '^OK|OK |voltou|removid|apagad|liberad|restaurad|arquivad|reativad|Concluid|CONCLUID|salvo') { 'ok' } else { 'info' }
    `$itens += [pscustomobject]@{ T = (`$s -replace '^(OK|--)\s+', ''); S = `$st }
}
if (`$itens.Count -gt 9) { `$itens = `$itens[-9..-1] }
$(if ($abrirDepois) { "try { Start-Process notepad.exe '" + $abrirDepois.Replace("'", "''") + "' } catch { }" })
Mostrar-Resultado `$itens '$($final.Replace("'","''"))' `$false
Atualizar
"@)
        Rodar-Tarefa $titulo $carregando $cod (Join-Path $PastaScripts $arq) $fim
    }

    # modo Basico / Avancado
    function Set-ModoHub([string]$m, [bool]$anim = $true) {
        $script:modoHub = $m
        if ($m -eq 'AVANCADO') {
            $ui.pnlAvancado.Visibility = 'Visible'
            if ($anim) { Animar-Entrada $ui.pnlAvancado 40 }
            Mover-Pilula $ui.thModo $ui.trkModo 1 2 $anim
        } else {
            $ui.pnlAvancado.Visibility = 'Collapsed'
            Mover-Pilula $ui.thModo $ui.trkModo 0 2 $anim
        }
        try { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; Set-Content -Path $ArqModoHub -Value $m -Encoding ASCII } catch { }
        Ajustar-Posicao
    }

    # Preparar para jogar
    $script:op = @{ Perfil = 'DESEMPENHO'; Ventoinhas = $true; FecharProgramas = $true; FecharLaunchers = $false; AjustesWindows = $true
                    LimparDns = $false; Prioridade = $true; Temperatura = $true; VoltarNormal = $true; Spotify = 'LEVE' }
    if (Test-Path $ArqOpcoes) {
        try { $j = Get-Content $ArqOpcoes -Raw | ConvertFrom-Json; foreach ($k in @($script:op.Keys)) { if ($null -ne $j.$k) { $script:op[$k] = $j.$k } } } catch { }
    }
    $mapaSw = [ordered]@{ swVent = 'Ventoinhas'; swFechar = 'FecharProgramas'; swLaunchers = 'FecharLaunchers'; swAjustes = 'AjustesWindows'
                          swDns = 'LimparDns'; swPrioridade = 'Prioridade'; swTemp = 'Temperatura'; swVoltar = 'VoltarNormal' }
    function Marcar-PP([string]$p, [bool]$anim = $true) { $script:op.Perfil = $p; Mover-Pilula $ui.thPP $ui.trkPP $(if ($p -eq 'FRESCO') { 1 } else { 0 }) 2 $anim }
    function Marcar-Sp([string]$s, [bool]$anim = $true) { $script:op.Spotify = $s; Mover-Pilula $ui.thSp $ui.trkSp $(switch ($s) { 'NORMAL' { 0 } 'FECHAR' { 2 } default { 1 } }) 3 $anim }
    function Abrir-Preparar {
        foreach ($k in $mapaSw.Keys) { $ui[$k].IsChecked = [bool]$script:op[$mapaSw[$k]] }
        if ($script:perfilAtual -eq 'FRESCO' -or $script:perfilAtual -eq 'DESEMPENHO') { $script:op.Perfil = $script:perfilAtual }
        $abertos = @(Get-Process -Name ($AppsForcar + $AppsGentis) -ErrorAction SilentlyContinue | ForEach-Object { $NomesApps[$_.ProcessName] } | Select-Object -Unique)
        $ui.stFecharSub.Text = if ($abertos.Count -eq 0) { 'nenhum aberto agora' } elseif ($abertos.Count -le 2) { 'abertos: ' + ($abertos -join ', ') } else { 'abertos: ' + $abertos[0] + ' +' + ($abertos.Count - 1) }
        Ir-Para 'pgPreparar'
        $win.Dispatcher.BeginInvoke([Action]{ Marcar-PP $script:op.Perfil $false; Marcar-Sp $script:op.Spotify $false }, [Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
    }
    function Confirmar-Preparar {
        foreach ($k in $mapaSw.Keys) { $script:op[$mapaSw[$k]] = [bool]$ui[$k].IsChecked }
        try { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; ($script:op | ConvertTo-Json) | Set-Content -Path $ArqOpcoes -Encoding UTF8 } catch { }
        $h = @{}; foreach ($k in $script:op.Keys) { $h[$k] = $script:op[$k] }
        $cod = "param(`$o) & '" + (Join-Path $PastaScripts 'preparar.ps1').Replace("'", "''") + "' -Op `$o"
        Rodar-Tarefa 'Preparando…' 'Ajustando o notebook para o jogo' $cod $h {
            param($res)
            $itens = @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] })
            $temAviso = @($itens | Where-Object { $_.S -eq 'aviso' }).Count -gt 0
            $ui.tfTitulo.Text = $(if ($temAviso) { 'Quase tudo pronto' } else { 'Tudo pronto!' })
            Mostrar-Resultado $itens $(if ($temAviso) { 'Veja os avisos abaixo. Pode abrir o jogo.' } else { 'Pode abrir o jogo. O vigia cuida do resto.' }) $true
            Atualizar
        }
    }

    # Inicializacao do Windows
    function Nome-Bonito([string]$n) {
        $m = [ordered]@{ 'Spotify' = 'Spotify'; 'Discord' = 'Discord'; 'Steam' = 'Steam'; 'Epic' = 'Epic Games'; 'Riot' = 'Riot Client'; 'Roblox' = 'Roblox'
                         'slack' = 'Slack'; 'Teams' = 'Teams'; 'WhatsApp' = 'WhatsApp'; 'EdgeAutoLaunch' = 'Microsoft Edge'; 'Chrome' = 'Chrome'
                         'Wallpaper' = 'Wallpaper Engine'; 'CapCut' = 'CapCut'; 'Notion' = 'Notion'; 'Gemini' = 'Gemini'; 'ChatGPT' = 'ChatGPT'; 'Copilot' = 'Copilot' }
        foreach ($k in $m.Keys) { if ($n -match [regex]::Escape($k)) { return $m[$k] } }
        return $n
    }
    function Icone-App([string]$exe) {
        try {
            if ($exe -and (Test-Path -LiteralPath $exe)) {
                $src = $null
                try {
                    if (-not ('OrbisIcone' -as [type])) { Add-Type -Name OrbisIcone -Namespace '' -MemberDefinition '[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern uint PrivateExtractIcons(string f, int i, int cx, int cy, IntPtr[] h, uint[] id, uint n, uint fl); [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);' }
                    foreach ($tam in 256, 128, 64) {
                        $h = New-Object IntPtr[] 1; $id = New-Object uint[] 1
                        if ([OrbisIcone]::PrivateExtractIcons($exe, 0, $tam, $tam, $h, $id, 1, 0) -gt 0 -and $h[0] -ne [IntPtr]::Zero) {
                            $src = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($h[0], [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
                            [void][OrbisIcone]::DestroyIcon($h[0]); break
                        }
                    }
                } catch { }
                if (-not $src) { $ic = [System.Drawing.Icon]::ExtractAssociatedIcon($exe); $src = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ic.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions()); $ic.Dispose() }
                $src.Freeze()
                $img = New-Object Windows.Controls.Image; $img.Source = $src; $img.Width = 30; $img.Height = 30; $img.VerticalAlignment = 'Center'
                [Windows.Media.RenderOptions]::SetBitmapScalingMode($img, 'HighQuality')
                return $img
            }
        } catch { }
        return (Novo-Icone 'E7E8' 'gray' 30)
    }
    function Abrir-Inicializacao {
        $ui.inLista.Children.Clear()
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Carregando…'; $tb.Margin = '0,12'; $tb.Foreground = $cinza
        [void]$ui.inLista.Children.Add($tb)
        Ir-Para 'pgInicializacao'
        Enfileirar 'Get-ItensInicializacao' $null {
            param($res)
            $ui.inLista.Children.Clear()
            $itens = @($res | Where-Object { $_ -and $_.PSObject.Properties['Nome'] })
            if ($itens.Count -eq 0) {
                $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Nenhum programa extra abre com o Windows.'; $tb.Margin = '0,12'; $tb.Foreground = $cinza
                [void]$ui.inLista.Children.Add($tb); return
            }
            $i = 0
            foreach ($it in $itens) {
                if ($i -gt 0) { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Margin = '42,0,0,0'; $ln.Background = $win.Resources['Linha']; [void]$ui.inLista.Children.Add($ln) }
                $g = New-Object Windows.Controls.Grid; $g.Margin = '0,9,0,9'
                [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = [Windows.GridLength]::Auto }))
                [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
                [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = [Windows.GridLength]::Auto }))
                $ic = Icone-App $it.Caminho
                $tx = New-Object Windows.Controls.TextBlock; $tx.Text = (Nome-Bonito $it.Nome); $tx.FontSize = 14.5; $tx.Foreground = $pretoTxt; $tx.VerticalAlignment = 'Center'; $tx.Margin = '12,0,0,0'
                [Windows.Controls.Grid]::SetColumn($tx, 1)
                $cb = New-Object Windows.Controls.CheckBox; $cb.Style = $win.Resources['Alavanca']
                [Windows.Controls.Grid]::SetColumn($cb, 2)
                $cb.IsChecked = [bool]$it.Ligado; $cb.Tag = $it.Nome; $cb.ToolTip = $it.Nome
                $cb.Add_Click({
                    $n = [string]$this.Tag; $v = [bool]$this.IsChecked; $bonito = Nome-Bonito $n
                    Executar-Acao ("Set-ItemInicializacao '" + $n.Replace("'", "''") + "' " + $(if ($v) { '$true' } else { '$false' })) $(if ($v) { "$bonito abre com o Windows." } else { "$bonito não abre mais sozinho." }) "Não consegui mudar $bonito."
                })
                [void]$g.Children.Add($ic); [void]$g.Children.Add($tx); [void]$g.Children.Add($cb)
                [void]$ui.inLista.Children.Add($g)
                $i++
            }
            Animar-Entrada $ui.inLista 30
            Ajustar-Posicao
        }
    }

    # botoes
    $ui.segBasico.Add_Click({ if ($script:modoHub -ne 'BASICO') { Set-ModoHub 'BASICO' } })
    $ui.segAvancado.Add_Click({ if ($script:modoHub -ne 'AVANCADO') { Set-ModoHub 'AVANCADO'; Atualizar } })
    $ui.btJogar.Add_Click({ Abrir-Preparar })
    $ui.btVoltarP.Add_Click({ foreach ($k in $mapaSw.Keys) { $script:op[$mapaSw[$k]] = [bool]$ui[$k].IsChecked }; Ir-Para 'pgInicio' })
    $ui.btVoltarI.Add_Click({ Ir-Para 'pgInicio' })
    $ui.ppDesemp.Add_Click({ Marcar-PP 'DESEMPENHO' })
    $ui.ppFresco.Add_Click({ Marcar-PP 'FRESCO' })
    $ui.spNormal.Add_Click({ Marcar-Sp 'NORMAL' })
    $ui.spLeve.Add_Click({ Marcar-Sp 'LEVE' })
    $ui.spFechar.Add_Click({ Marcar-Sp 'FECHAR' })
    $ui.btPronto.Add_Click({ Confirmar-Preparar })
    $ui.btTfVoltar.Add_Click({ Ir-Para 'pgInicio'; Atualizar; if ($script:area -eq 'TRABALHO') { Atualizar-Trabalho } })
    $ui.btTfFechar.Add_Click({ $win.Close() })
    # TEMA AO VIVO: recolore a janela inteira sem fechar nem reabrir
    $paresTema = [ordered]@{}
    foreach ($k in $MapaEscuro.Keys) { $paresTema[$k] = $MapaEscuro[$k] }
    $paresTema['#248A3D'] = '#30D158'; $paresTema['#C93400'] = '#FF9F0A'
    function Hex-Cor($c) { '#{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B }
    function Mapa-Tema([bool]$paraEscuro) {
        $m = @{}
        foreach ($k in $paresTema.Keys) { if ($paraEscuro) { $m[$k] = $paresTema[$k] } elseif (-not $m.ContainsKey($paresTema[$k])) { $m[$paresTema[$k]] = $k } }
        $m
    }
    function Recolorir($raiz) {
        $m = Mapa-Tema $script:escuroAgora
        $vistos = New-Object 'System.Collections.Generic.HashSet[object]'
        $pilha = New-Object System.Collections.Stack; $pilha.Push($raiz)
        while ($pilha.Count) {
            $el = $pilha.Pop()
            if (-not ($el -is [Windows.DependencyObject]) -or -not $vistos.Add($el)) { continue }
            if ($el -is [Windows.FrameworkElement] -and $el.Tag -eq 'pular-tema') { continue }
            $props = @()
            if ($el -is [Windows.Controls.Control]) { $props += [Windows.Controls.Control]::BackgroundProperty, [Windows.Controls.Control]::ForegroundProperty, [Windows.Controls.Control]::BorderBrushProperty; try { [void]$el.ApplyTemplate() } catch { } }
            if ($el -is [Windows.Controls.Border]) { $props += [Windows.Controls.Border]::BackgroundProperty, [Windows.Controls.Border]::BorderBrushProperty }
            if ($el -is [Windows.Controls.Panel]) { $props += [Windows.Controls.Panel]::BackgroundProperty }
            if ($el -is [Windows.Controls.TextBlock]) { $props += [Windows.Controls.TextBlock]::ForegroundProperty }
            if ($el -is [Windows.Shapes.Shape]) { $props += [Windows.Shapes.Shape]::FillProperty, [Windows.Shapes.Shape]::StrokeProperty }
            foreach ($dp in $props) {
                $b = $el.GetValue($dp)
                if ($b -isnot [Windows.Media.SolidColorBrush]) { continue }
                if ([Windows.DependencyPropertyHelper]::GetValueSource($el, $dp).BaseValueSource -eq 'Inherited') { continue }
                $h = Hex-Cor $b.Color
                # branco de TEXTO, borda ou brilho translúcido fica branco
                if ($h -eq '#FFFFFF' -and ($b.Color.A -lt 255 -or $dp.Name -ne 'Background')) { continue }
                if ($m.ContainsKey($h)) {
                    $c = [Windows.Media.ColorConverter]::ConvertFromString($m[$h]); $c.A = $b.Color.A
                    $nb = New-Object Windows.Media.SolidColorBrush $c; $nb.Opacity = $b.Opacity; $nb.Freeze(); $el.SetValue($dp, $nb)
                }
            }
            if ($el -is [Windows.Media.Visual] -or $el -is [Windows.Media.Media3D.Visual3D]) {
                $n = [Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                for ($i = 0; $i -lt $n; $i++) { $pilha.Push([Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
            }
            foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($el)) { if ($c -is [Windows.DependencyObject]) { $pilha.Push($c) } }
        }
    }
    # recolore a moldura sem descer nas paginas escondidas, e a pagina atual
    function Recolorir-Raiz($raiz, [string]$pag) {
        $paginas = @('pgEntrada', 'pgInicio', 'pgPreparar', 'pgTarefa', 'pgInicializacao', 'pgExtras', 'pgJogos', 'pgFaxina', 'pgDuplicados', 'pgDrivers', 'pgConfig') | Where-Object { $ui[$_] }
        foreach ($p in $paginas) { if ($p -ne $pag) { $ui[$p].Tag = 'pular-tema' } }
        Recolorir $raiz
        foreach ($p in $paginas) { if ($ui[$p].Tag -eq 'pular-tema') { $ui[$p].Tag = $null } }
        $script:temaPag[$pag] = $script:escuroAgora
    }
    function Marcar-Alavanca([bool]$anim) {
        foreach ($s in '', 'E') {
            $kn = $ui["knTema$s"]; $ic = $ui["icTema$s"]
            $x = $(if ($script:escuroAgora) { 34 } else { 0 })
            if ($anim) { Animar $kn.RenderTransform $propX $x 260 0 $suave } else { $kn.RenderTransform.X = $x }
            $ic.Text = $(if ($script:escuroAgora) { [string][char]0xE708 } else { [string][char]0xE706 })
            $ic.Foreground = $(if ($script:escuroAgora) { [Windows.Media.Brushes]::White } else { & $cor '#FF9F0A' })
            $kn.Background = $(if ($script:escuroAgora) { & $cor '#2878FF' } else { [Windows.Media.Brushes]::White })
        }
    }
    function Trocar-Tema {
        $script:escuroAgora = -not $script:escuroAgora
        $script:tema = $(if ($script:escuroAgora) { 'ESCURO' } else { 'CLARO' })
        $script:escuro = $script:escuroAgora
        if ($script:escuroAgora) { $script:pretoTxt = & $cor '#F2F2F7'; $script:verde = & $cor '#30D158'; $script:laranja = & $cor '#FF9F0A'; $script:vermelho = & $cor '#FF6961' }
        else { $script:pretoTxt = & $cor '#1D1D1F'; $script:verde = & $cor '#248A3D'; $script:laranja = & $cor '#C93400'; $script:vermelho = & $cor '#D70015' }
        foreach ($k in @($win.Resources.Keys)) {
            $b = $win.Resources[$k]
            if ($b -is [Windows.Media.SolidColorBrush] -and -not $b.IsFrozen) { $m = Mapa-Tema $script:escuroAgora; $h = Hex-Cor $b.Color; if ($m.ContainsKey($h)) { $b.Color = [Windows.Media.ColorConverter]::ConvertFromString($m[$h]) } }
        }
        # so a tela visivel agora; as outras se ajustam quando abrirem
        $script:temaPag = @{}
        Recolorir-Raiz $win.Content $script:pagina
        $png = Join-Path $PastaKit $(if ($script:escuroAgora) { 'app\logo\logo-escuro.png' } else { 'app\logo\logo-claro.png' })
        if (-not $script:cacheLogo) { $script:cacheLogo = @{} }
        if (-not $script:cacheLogo[$png] -and (Test-Path $png)) { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = [Uri]$png; $bi.EndInit(); $bi.Freeze(); $script:cacheLogo[$png] = $bi }
        if ($script:cacheLogo[$png]) { $bi = $script:cacheLogo[$png]; $ui.imgLogoP.Source = $bi; $ui.imgIcone.Source = $bi }
        Fundo-Area $script:area
        try { $h = (New-Object System.Windows.Interop.WindowInteropHelper $win).Handle; $e = [int]$script:escuroAgora; [void][OtimizadorNativo]::DwmSetWindowAttribute($h, 20, [ref]$e, 4) } catch { }
        Marcar-Alavanca $true
    }
    $script:escuroAgora = $escuro; $escuroXaml = $escuro; $script:temaPag = @{}; foreach ($p in 'pgEntrada', 'pgInicio', 'pgPreparar', 'pgTarefa', 'pgInicializacao', 'pgExtras', 'pgJogos', 'pgFaxina', 'pgDuplicados', 'pgDrivers', 'pgConfig', 'pgImpacto') { $script:temaPag[$p] = $escuro }
    $ui.btTema.Add_Click({ Trocar-Tema; $script:cfg.Tema = $script:tema; Salvar-Config })
    $ui.btTemaE.Add_Click({ Trocar-Tema; $script:cfg.Tema = $script:tema; Salvar-Config })
    Marcar-Alavanca $false
    $ui.btPararVigia.Add_Click({ Executar-Acao 'Stop-Vigia -Restaurar; $e = Get-VigiaEstado; $ok = -not ($e -and $e.Vivo); if ((Get-Extras).Auto) { [void](Start-Vigia -Espera) }; $ok' 'Vigia parado e refrigeração de volta ao normal.' 'Não consegui parar o vigia.' })
    $emParte = 'Ficou só em parte: confira se o notebook está na tomada e tente de novo.'
    $ui.segDesemp.Add_Click({ Marcar-Perfil 'DESEMPENHO'; Executar-Acao '[void](Set-PerfilEnergia DESEMPENHO -Silencioso); Test-PerfilAplicado DESEMPENHO' $(switch ($script:fanTipo) { 'Acer' { 'Desempenho: turbo, modo Desempenho e ventoinhas no máximo.' } { $_ -in 'Asus', 'Lenovo' } { 'Desempenho: turbo e modo de máximo desempenho do fabricante.' } default { 'Desempenho: turbo ligado.' } }) $emParte })
    $ui.segFresco.Add_Click({ Marcar-Perfil 'FRESCO'; Executar-Acao '[void](Set-PerfilEnergia FRESCO -Silencioso); Test-PerfilAplicado FRESCO' $(if ($script:fanTipo -eq 'Acer') { 'Fresco: sem turbo e ventoinhas no automático.' } else { 'Fresco: sem turbo, esquenta menos.' }) $emParte })
    $ui.segNormal.Add_Click({ Marcar-Perfil 'NORMAL'; Executar-Acao '[void](Set-PlanoNormal); Test-PerfilAplicado NORMAL' $(if ($script:fanTipo -eq 'Acer') { 'Normal: economia e ventoinhas no automático.' } else { 'Normal: o plano que o seu PC usava.' }) $emParte })
    # ventoinhas: os botoes mudam conforme o que o PC oferece
    $script:fanTipo = 'Acer'; $script:fanN = 4
    function Marcar-Fan([string]$v, [bool]$anim = $true) {
        $i = switch ($v) { 'Maximo' { 3 } 'Personalizado' { $n = 0; try { $n = [int](Get-Content (Join-Path $PastaBackup 'ventoinha-nivel.txt') -ErrorAction Stop) } catch { }; if ($n -ge 70) { 2 } else { 1 } } default { 0 } }
        Mover-Pilula $ui.thFan $ui.trkFan $i $script:fanN $anim
    }
    function Escolher-Fan([int]$i) {
        if ($script:fanTipo -eq 'Acer' -and $i -in 1, 2) { Set-Content (Join-Path $PastaBackup 'ventoinha-nivel.txt') $(if ($i -eq 1) { 50 } else { 70 }) -Encoding ASCII }
        Mover-Pilula $ui.thFan $ui.trkFan $i $script:fanN $true
        $nome = @($ui.fvAuto, $ui.fv50, $ui.fv70, $ui.fvMax)[$i].Tag
        Executar-Acao ("Set-NivelVentoinha '{0}' {1}" -f $script:fanTipo, $i) ('Ventoinhas: ' + $nome + '.') 'Este computador não aceitou a mudança.'
    }
    $ui.fvAuto.Add_Click({ Escolher-Fan 0 }); $ui.fv50.Add_Click({ Escolher-Fan 1 }); $ui.fv70.Add_Click({ Escolher-Fan 2 }); $ui.fvMax.Add_Click({ Escolher-Fan 3 })
    $ui.fvAuto.Tag = 'Auto'; $ui.fv50.Tag = '50%'; $ui.fv70.Tag = '70%'; $ui.fvMax.Tag = 'Máximo'
    $ui.btNitro.Add_Click({ if ($script:appFan) { try { Start-Process $script:appFan } catch { Mostrar-Msg 'Não consegui abrir o app do fabricante.' } } })
    function Configurar-Ventoinhas {
        Enfileirar 'Get-ControleVentoinha' $null {
            param($res)
            $c = @($res | Where-Object { $_ -and $_.PSObject.Properties['Tipo'] })[-1]; if (-not $c) { return }
            $script:fanTipo = $c.Tipo
            Log-Teste ('    ventoinhas: ' + $c.Tipo + $(if ($c.Niveis.Count) { ' (' + ($c.Niveis -join ', ') + ')' } else { '' }) + $(if ($c.App) { ' · app: ' + $c.App.Nome } else { '' }))
            if ($c.App) { $script:appFan = $c.App.Abrir; $ui.txNitro.Text = $c.App.Nome; $ui.btNitro.Visibility = 'Visible' }
            if ($c.Tipo -eq 'Nenhum') {
                $ui.trkFan.Parent.Visibility = 'Collapsed'
                if (-not $c.App) { $ui.secVent.Visibility = 'Collapsed'; $ui.grdVent.Visibility = 'Collapsed' }
                return
            }
            $ui.secVent.Visibility = 'Visible'; $ui.grdVent.Visibility = 'Visible'
            $ui.secVent.Text = $(switch ($c.Tipo) { 'Windows' { 'Refrigeração' } 'Acer' { 'Ventoinhas' } default { 'Ventoinhas (modo do fabricante)' } })
            $ui.trkFan.Parent.ToolTip = $c.Dica
            if ($c.Tipo -in 'Asus', 'Lenovo') { $ui.txSwVent.Text = 'Modo de máximo desempenho'; $ui.swVent.Parent.Visibility = 'Visible'; $ui.swVent.IsChecked = [bool]$script:op.Ventoinhas }
            $bts = @($ui.fvAuto, $ui.fv50, $ui.fv70, $ui.fvMax)
            $script:fanN = $c.Niveis.Count
            if ($c.Tipo -ne 'Acer') {
                for ($k = 0; $k -lt 4; $k++) {
                    if ($k -lt $script:fanN) { $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $c.Niveis[$k]; $tb.FontWeight = 'SemiBold'; $bts[$k].Content = $tb; $bts[$k].Tag = $c.Niveis[$k]; $bts[$k].Visibility = 'Visible' }
                    else { $bts[$k].Visibility = 'Collapsed' }
                }
                $ui.fvAuto.Parent.Columns = $script:fanN
            }
            $script:fanAtual = [int]$c.Atual
            [void]$win.Dispatcher.BeginInvoke([Action]{ Mover-Pilula $ui.thFan $ui.trkFan $script:fanAtual $script:fanN $false }, [Windows.Threading.DispatcherPriority]::Loaded)
        }
    }
    $ui.btInicio.Add_Click({ Abrir-Inicializacao })
    $ui.btJgGuia.Add_Click({ Start-Process notepad.exe (Join-Path $PastaKit 'GUIA-DOS-JOGOS.txt') })
    $ui.btAjuda.Add_Click({ Start-Process notepad.exe (Join-Path $PastaKit 'COMO-USAR.txt') })
    $ui.btLimpeza.Add_Click({ Rodar-Script 'Limpeza' 'Apagando arquivos temporários velhos…' 'limpeza.ps1' 'Limpeza concluída.' $null })
    $ui.btDiag.Add_Click({ Rodar-Script 'Diagnóstico' 'Analisando o notebook (leva 1 a 2 minutos)…' 'diagnostico.ps1' 'Relatório aberto no Bloco de Notas.' (Join-Path $PastaKit 'relatorios\relatorio.txt') })
    $ui.btGpu.Add_Click({ Rodar-Script 'Checar GPU' 'Verificando a placa de vídeo…' 'diagnostico-gpu.ps1' 'Relatório aberto no Bloco de Notas.' (Join-Path $PastaKit 'relatorios\relatorio-gpu.txt') })
    $ui.btRestaurar.Add_Click({
        if (Perguntar-Antes 'restaurar' 'Restaurar tudo' 'Desfaz todas as mudanças que o Orbis fez: plano de energia, ajustes do Windows, ventoinhas e o resto, usando as cópias guardadas antes de cada mudança.' 'Seus arquivos e programas ficam como estão. O que foi limpo (temporários, cache) não volta, mas também não faz falta.' 'Depois disso o PC fica como era antes do Orbis. Dá para otimizar de novo quando quiser.' 'Restaurar') { Rodar-Script 'Restaurar tudo' 'Voltando tudo como era antes…' 'restaurar.ps1' 'Pronto. Tudo voltou como era antes do kit.' $null }
    })

    # Recursos extras
    $mapaExtras = [ordered]@{ swxAuto = 'Auto'; swxHist = 'Historico'; swxCarga = 'Carga80'; swxPonto = 'PontoRestauracao'; swxSemInt = 'SemInterrupcao' }
    $textosExtras = @{
        'Auto1' = 'Preparar automático ligado: quando um jogo abrir, o notebook se prepara sozinho.'; 'Auto0' = 'Preparar automático desligado.'
        'Historico1' = 'Histórico ligado: cada partida fica salva.'; 'Historico0' = 'Histórico desligado (as partidas salvas continuam).'
        'Carga801' = 'Limite de 80% ligado: a bateria para de carregar em 80%.'; 'Carga800' = 'Limite desligado: a bateria volta a carregar até 100%.'
        'PontoRestauracao1' = 'Ponto de restauração semanal ligado (criado no próximo Preparar).'; 'PontoRestauracao0' = 'Ponto de restauração semanal desligado.'
        'SemInterrupcao1' = 'Jogo sem interrupção ligado: o Windows não reinicia sozinho com você logado.'; 'SemInterrupcao0' = 'Jogo sem interrupção desligado: tudo voltou como era.'
    }
    function Msg-Extras([string]$t) { $ui.stxMsg.Text = $t; $ui.stxMsg.Opacity = 0; Animar $ui.stxMsg $propOp 1 250 }
    function Abrir-Extras {
        foreach ($k in $mapaExtras.Keys) { $ui[$k].IsEnabled = $false }
        $ui.stxMsg.Text = ''
        Ir-Para 'pgExtras'
        Enfileirar 'Get-ExtrasEstado' $null {
            param($res)
            $e = @($res)[-1]
            if (-not $e) { return }
            foreach ($k in $mapaExtras.Keys) { $ui[$k].IsChecked = [bool]$e[$mapaExtras[$k]]; $ui[$k].IsEnabled = $true }
            if (-not $e.Carga80Suporte) { $ui.swxCarga.IsEnabled = $false; $ui.stxCargaSub.Text = 'não disponível neste notebook' }
        }
    }
    foreach ($k in $mapaExtras.Keys) {
        $ui[$k].Tag = $mapaExtras[$k]
        $ui[$k].Add_Click({
            $n = [string]$this.Tag; $v = [bool]$this.IsChecked
            $script:extraCb = $this; $script:extraTxt = $textosExtras[$n + $(if ($v) { '1' } else { '0' })]
            foreach ($c in $mapaExtras.Keys) { $ui[$c].IsEnabled = $false }
            Msg-Extras 'Aplicando…'
            Enfileirar ("Set-Extra '" + $n + "' " + $(if ($v) { '$true' } else { '$false' })) $null {
                param($res)
                $ok = ($res -and @($res)[-1] -eq $true)
                foreach ($c in $mapaExtras.Keys) { $ui[$c].IsEnabled = $true }
                if ($script:extraCb.Tag -eq 'Carga80' -and $ui.stxCargaSub.Text -like 'não*') { $ui.swxCarga.IsEnabled = $false }
                if ($ok) { Msg-Extras $script:extraTxt } else { $script:extraCb.IsChecked = -not [bool]$script:extraCb.IsChecked; Msg-Extras 'Não consegui mudar essa opção. Nada foi alterado.' }
                Atualizar
            }
        })
    }
    # ferramentas: rodam numa thread propria e mostram o resultado
    function Rodar-Extra([string]$titulo, [string]$carregando, [string]$chamada, [string]$final) {
        $cod = ". '" + (Join-Path $PastaScripts 'comum.ps1').Replace("'", "''") + "'; " + $chamada
        $fim = [scriptblock]::Create("param(`$res) `$itens = @(`$res | Where-Object { `$_ -and `$_.PSObject.Properties['T'] }); Mostrar-Resultado `$itens '" + $final.Replace("'", "''") + "' `$false")
        Rodar-Tarefa $titulo $carregando $cod $null $fim
    }
    $ui.btExtras.Add_Click({ Abrir-Extras })
    $ui.btVoltarE.Add_Click({ Ir-Para 'pgInicio' })
    $ui.btxPing.Add_Click({ Rodar-Extra 'Teste de ping' 'Medindo a sua conexão (uns 20 segundos)…' 'Test-PingJogos' 'Medido agora, no seu Wi-Fi.' })
    $ui.btxShader.Add_Click({ Rodar-Extra 'Cache de shaders' 'Limpando o cache de shaders…' 'Clear-CacheShaders' 'Pronto.' })
    $ui.btxSaude.Add_Click({ Rodar-Extra 'Saúde da bateria e do SSD' 'Lendo a bateria e o SSD…' 'Get-SaudeBateriaSsd' 'Só leitura: nada foi alterado.' })
    $ui.btxHist.Add_Click({ Rodar-Extra 'Histórico de partidas' 'Lendo o histórico…' 'Get-Historico 8' 'Últimas partidas (mais recente primeiro).' })
    # resolucao do VALORANT
    $arqValRes = Join-Path $PastaBackup 'valorant-res.txt'
    $subsRes = @{ '1280x720' = 'imagem normal (16:9), sem esticar'; '1280x960' = '4:3 esticada, mais nítida; uns FPS a menos'; '1024x768' = 'a que rodou melhor no seu PC (~120 FPS)' }
    $script:valRes = '1024x768'
    try { if (Test-Path $arqValRes) { $r = (Get-Content $arqValRes -Raw).Trim(); if ($subsRes.ContainsKey($r)) { $script:valRes = $r } } } catch { }
    function Marcar-Res([string]$r, [bool]$anim = $true) {
        $script:valRes = $r; $ui.stxResSub.Text = $subsRes[$r]
        Mover-Pilula $ui.thRes $ui.trkRes $(switch ($r) { '1280x720' { 0 } '1024x768' { 2 } default { 1 } }) 3 $anim
        try { Set-Content $arqValRes $r -Encoding ASCII } catch { }
    }
    $ui.rs720.Add_Click({ Marcar-Res '1280x720' })
    $ui.rs960.Add_Click({ Marcar-Res '1280x960' })
    $ui.rs768.Add_Click({ Marcar-Res '1024x768' })
    $ui.trkRes.Add_SizeChanged({ Marcar-Res $script:valRes $false })
    $ui.btxValorant.Add_Click({
        $wh = $script:valRes -split 'x'
        Rodar-Extra 'Otimizar VALORANT' 'Ajustando os arquivos do VALORANT…' ("& '" + (Join-Path $PastaScripts 'valorant.ps1').Replace("'", "''") + "' -Largura " + [int]$wh[0] + " -Altura " + [int]$wh[1]) 'Abra o VALORANT e confira o checklist do guia.'
    })
    $ui.btxValRest.Add_Click({ Rodar-Extra 'Restaurar VALORANT' 'Voltando as configurações do VALORANT…' ("& '" + (Join-Path $PastaScripts 'valorant.ps1').Replace("'", "''") + "' -Restaurar") 'Pronto.' })

    # AREAS: JOGOS | TRABALHO
    $ArqArea = Join-Path $PastaBackup 'hub-area.txt'
    $comumTxt = ". '" + (Join-Path $PastaScripts 'comum.ps1').Replace("'", "''") + "'; "
    function Fundo-Area([string]$a) {
        $topo = $(if ($a -eq 'TRABALHO') { if ($escuro) { '#0A1A22' } else { '#E2F3F8' } } else { if ($escuro) { '#0C1222' } else { '#E8EFFF' } })
        $base = $(if ($escuro) { '#09090B' } else { '#F5F5F7' })
        $g = New-Object Windows.Media.LinearGradientBrush
        $g.StartPoint = '0,0'; $g.EndPoint = '0,340'; $g.MappingMode = 'Absolute'
        [void]$g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString($topo)), 0))
        [void]$g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString($base)), 1))
        $win.Background = $g
        try {
            $h = (New-Object System.Windows.Interop.WindowInteropHelper $win).Handle
            if ($h -ne [IntPtr]::Zero) {
                $c = [Windows.Media.ColorConverter]::ConvertFromString($topo); $bgr = [int]$c.R + ([int]$c.G -shl 8) + ([int]$c.B -shl 16)
                [void][OtimizadorNativo]::DwmSetWindowAttribute($h, 35, [ref]$bgr, 4)
            }
        } catch { }
    }
    function Ind-Area { @{ JOGOS = 0; TRABALHO = 1; AMBOS = 2 }[[string]$script:area] }
    function Mostrar-Area {
        foreach ($p in @(@('pnlJogos', 'JOGOS'), @('pnlTrabalho', 'TRABALHO'), @('pnlAmbos', 'AMBOS'))) { $ui[$p[0]].Visibility = $(if ($script:area -eq $p[1]) { 'Visible' } else { 'Collapsed' }) }
        $ui.trkModo.Parent.Visibility = $(if ($script:area -eq 'JOGOS') { 'Visible' } else { 'Collapsed' })
    }
    function Set-Area([string]$a, [bool]$anim = $true) {
        $script:area = $a
        $trab = ($a -eq 'TRABALHO')
        Mostrar-Area
        Mover-Pilula $ui.thArea $ui.trkArea (Ind-Area) 3 $anim
        Fundo-Area $a
        if ($a -eq 'JOGOS') { [void]$win.Dispatcher.BeginInvoke([Action]{ Mover-Pilula $ui.thModo $ui.trkModo $(if ($script:modoHub -eq 'AVANCADO') { 1 } else { 0 }) 2 $false; if ($script:perfilAtual) { Marcar-Perfil $script:perfilAtual $false } }, [Windows.Threading.DispatcherPriority]::Loaded) }
        if ($anim) { Animar-Entrada $ui[@{ JOGOS = 'pnlJogos'; TRABALHO = 'pnlTrabalho'; AMBOS = 'pnlAmbos' }[$a]] 40 }
        try { Set-Content -Path $ArqArea -Value $a -Encoding ASCII } catch { }
        if ($a -ne 'JOGOS') { Atualizar-Trabalho }
        Ajustar-Posicao
    }
    $ui.arJogos.Add_Click({ if ($script:area -ne 'JOGOS') { Set-Area 'JOGOS' } })
    $ui.arTrabalho.Add_Click({ if ($script:area -ne 'TRABALHO') { Set-Area 'TRABALHO' } })
    $ui.arAmbos.Add_Click({ if ($script:area -ne 'AMBOS') { Set-Area 'AMBOS' } })
    $ui.trkArea.Add_SizeChanged({ Mover-Pilula $ui.thArea $ui.trkArea (Ind-Area) 3 $false })

    # tarefas de fundo SEM trocar de pagina
    $script:fundos = New-Object System.Collections.ArrayList
    $fundoTimer = New-Object System.Windows.Threading.DispatcherTimer
    $fundoTimer.Interval = [TimeSpan]::FromMilliseconds(400)
    $fundoTimer.Add_Tick({
        foreach ($t in @($script:fundos)) {
            if (-not $t.H.IsCompleted) { continue }
            $res = $null; try { $res = $t.PS.EndInvoke($t.H) } catch { }
            try { $t.PS.Runspace.Dispose(); $t.PS.Dispose() } catch { }
            $script:fundos.Remove($t)
            try { & $t.Fim $res } catch { }
        }
        if ($script:fundos.Count -eq 0) { $fundoTimer.Stop() }
    })
    function Rodar-Fundo([string]$codigo, [scriptblock]$fim) {
        $ps = [powershell]::Create(); $ps.Runspace = [runspacefactory]::CreateRunspace(); $ps.Runspace.Open()
        [void]$ps.AddScript($comumTxt + $codigo)
        [void]$script:fundos.Add(@{ PS = $ps; H = $ps.BeginInvoke(); Fim = $fim })
        $fundoTimer.Start()
    }

    # cartoes do Modo Trabalho
    $script:updConsultado = $null
    function Atualizar-Trabalho {
        Enfileirar 'Get-StatusTrabalho' $null {
            param($res)
            $r = @($res)[-1]; if ($r -isnot [hashtable]) { return }
            if ($r.LivreGB) {
                $ui.stTrDisco.Text = ('{0:N0} GB' -f $r.LivreGB)
                $ui.stTrDisco.Foreground = $(if ($r.LivreGB -lt 20) { $vermelho } elseif ($r.LivreGB -lt 50) { $laranja } else { $pretoTxt })
                Barra 'brTrDisco' (1 - $r.LivreGB / $r.TotalGB) $(if ($r.LivreGB -lt 20) { $barVermelho } else { $null })
            }
            if ($null -ne $r.Lixo) {
                $ui.stTrLixo.Text = $(if ($r.Lixo -ge 1GB) { '{0:N1} GB' -f ($r.Lixo / 1GB) } else { '{0:N0} MB' -f ($r.Lixo / 1MB) })
                $ui.stTrLixo.Foreground = $(if ($r.Lixo -ge 5GB) { $laranja } else { $pretoTxt })
            }
            if ($null -ne $r.DriversProb) {
                $ui.stTrDrv.Text = $(if ($r.DriversProb -gt 0) { '{0} com problema' -f $r.DriversProb } else { 'Tudo OK' })
                $ui.stTrDrv.Foreground = $(if ($r.DriversProb -gt 0) { $laranja } else { $verde })
                $ui.stTrDrvSub.Text = $(if ($r.DriversVelhos -gt 0) { '{0} antigo(s)' -f $r.DriversVelhos } else { 'nenhum antigo' })
            }
        }
        # Windows Update: consulta 1x por abertura
        if (-not $script:updConsultado) {
            $script:updConsultado = Get-Date
            $ui.stTrUpd.Text = '…'; $ui.stTrUpdSub.Text = 'verificando'
            Rodar-Fundo 'Get-StatusAtualizacoes' {
                param($res)
                $w = @($res)[-1]; if ($w -isnot [hashtable]) { return }
                if ($w.Erro) { $ui.stTrUpd.Text = 'Sem resposta'; $ui.stTrUpd.Foreground = $cinza; $ui.stTrUpdSub.Text = 'sem internet?' }
                elseif ($w.Pendentes -gt 0) { $ui.stTrUpd.Text = ('{0} pendente(s)' -f $w.Pendentes); $ui.stTrUpd.Foreground = $laranja; $ui.stTrUpdSub.Text = 'clique em Atualizações' }
                else { $ui.stTrUpd.Text = 'Em dia'; $ui.stTrUpd.Foreground = $verde; $ui.stTrUpdSub.Text = $(if ($w.UltimaDias -ge 0) { 'última há {0} dia(s)' -f $w.UltimaDias } else { ' ' }) }
                if ($w.Reiniciar) { $ui.stTrUpdSub.Text = 'reinicie para terminar' }
            }
        }
    }

    # FAXINA
    function Tam-Txt([double]$b) { if ($b -ge 1GB) { '{0:N1} GB' -f ($b / 1GB) } elseif ($b -ge 1MB) { '{0:N0} MB' -f ($b / 1MB) } else { '0 MB' } }
    $iconesFx = @{ Temp = @('E8B7', 'orange'); Lixeira = @('E74D', 'gray'); Navegadores = @('E774', 'teal'); Erros = @('E7BA', 'red'); Atualizacoes = @('E895', 'blue') }
    function Atualizar-BotaoFaxina {
        $s = 0; foreach ($c in $script:fxCbs) { if ($c.IsChecked) { $s += [double]$c.Tag.B } }
        $ui.fxLimparTxt.Text = $(if ($s -gt 0) { 'Limpar ' + (Tam-Txt $s) } else { 'Nada selecionado' })
        $ui.btFxLimpar.IsEnabled = ($s -gt 0)
    }
    function Abrir-Faxina {
        $ui.fxLista.Children.Clear(); $script:fxCbs = @()
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Medindo o que dá para limpar…'; $tb.Margin = '0,12'; $tb.Foreground = $cinza
        [void]$ui.fxLista.Children.Add($tb); $ui.btFxLimpar.IsEnabled = $false; $ui.fxLimparTxt.Text = 'Medindo…'
        Ir-Para 'pgFaxina'
        Enfileirar 'Get-ItensFaxina' $null {
            param($res)
            $ui.fxLista.Children.Clear(); $script:fxCbs = @()
            $i = 0
            foreach ($it in @($res | Where-Object { $_ -and $_.PSObject.Properties['Id'] })) {
                if ($i -gt 0) { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Margin = '42,0,0,0'; $ln.Background = $win.Resources['Linha']; [void]$ui.fxLista.Children.Add($ln) }
                $g = New-Object Windows.Controls.Grid; $g.Margin = '0,9,0,9'
                foreach ($w in 'Auto', '*', 'Auto', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $(if ($w -eq 'Auto') { [Windows.GridLength]::Auto } else { New-Object Windows.GridLength 1, 'Star' }); [void]$g.ColumnDefinitions.Add($cd) }
                $ic = Novo-Icone $iconesFx[$it.Id][0] $iconesFx[$it.Id][1] 30
                $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '12,0,8,0'; $sp.VerticalAlignment = 'Center'
                $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $it.Nome; $t1.FontSize = 14; $t1.Foreground = $pretoTxt
                $t2 = New-Object Windows.Controls.TextBlock; $t2.FontSize = 12; $t2.TextWrapping = 'Wrap'
                if ($it.Aviso) { $t2.Text = $it.Aviso; $t2.Foreground = $laranja } else { $t2.Text = $it.Desc; $t2.Foreground = $cinza }
                [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [Windows.Controls.Grid]::SetColumn($sp, 1)
                $tm = New-Object Windows.Controls.TextBlock; $tm.Text = (Tam-Txt $it.B); $tm.FontSize = 14; $tm.FontWeight = 'SemiBold'; $tm.Foreground = $pretoTxt; $tm.VerticalAlignment = 'Center'; $tm.Margin = '0,0,12,0'
                [Windows.Controls.Grid]::SetColumn($tm, 2)
                $cb = New-Object Windows.Controls.CheckBox; $cb.Style = $win.Resources['Alavanca']; $cb.Tag = $it
                $cb.IsChecked = ($it.B -gt 1MB); $cb.IsEnabled = ($it.B -gt 0)
                $cb.Add_Click({ Atualizar-BotaoFaxina })
                [Windows.Controls.Grid]::SetColumn($cb, 3)
                [void]$g.Children.Add($ic); [void]$g.Children.Add($sp); [void]$g.Children.Add($tm); [void]$g.Children.Add($cb)
                [void]$ui.fxLista.Children.Add($g); $script:fxCbs += $cb
                $i++
            }
            Atualizar-BotaoFaxina
            Animar-Entrada $ui.fxLista 30
            Ajustar-Posicao
        }
    }
    $ui.btFxLimpar.Add_Click({
        $ids = @($script:fxCbs | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag.Id })
        if (-not $ids.Count) { return }
        $explica = @{
            Temp = '• Arquivos temporários: sobras que programas e instalações deixam para trás.'
            Lixeira = '• Lixeira: esvazia a Lixeira do Windows.'
            Navegadores = '• Cache dos navegadores: cópias de sites guardadas para abrir mais rápido.'
            Erros = '• Relatórios de erro: registros de travamentos com mais de 30 dias.'
            Atualizacoes = '• Sobras de atualizações: cópias de downloads do Windows Update. Se alguma ainda for necessária, ele baixa de novo.'
        }
        $faz = 'Vou apagar só isto:' + "`n" + ((@($ids | ForEach-Object { $explica[$_] }) | Where-Object { $_ }) -join "`n")
        $nota = 'Tudo isso o Windows e os programas recriam sozinhos quando precisam. Os sites podem abrir um pouquinho mais devagar só na primeira vez.'
        if ($ids -contains 'Lixeira') { $nota = 'O que está na Lixeira some de vez. Se tiver algo lá que você ainda quer, tire antes. ' + $nota }
        $chaveFx = $(if ($ids -contains 'Lixeira') { 'faxina-lixeira' } else { 'faxina' })
        if (-not (Perguntar-Antes $chaveFx 'Antes de limpar' $faz 'Seus documentos, fotos, programas, senhas, favoritos e logins dos sites não são tocados.' $nota 'Limpar')) { return }
        Rodar-Tarefa 'Limpando…' 'Apagando só sobras e cache. Pode levar um minuto.' ('param($i) ' + $comumTxt + 'Invoke-Faxina $i') $ids {
            param($res)
            $itens = @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] })
            $sobrou = (-not $itens.Count) -or @($itens | Where-Object { $_.S -eq 'aviso' }).Count -gt 0
            $ui.tfTitulo.Text = $(if ($sobrou) { 'Limpei o que deu' } else { 'PC em dia!' })
            Mostrar-Resultado $itens $(if ($sobrou) { 'O que ficou está em uso. Feche os programas e limpe de novo.' } else { 'Tudo conferido depois de limpar.' }) $false
        }
    })
    $ui.btFaxina.Add_Click({ Abrir-Faxina })
    $ui.btVoltarF.Add_Click({ Ir-Para 'pgInicio'; Atualizar-Trabalho })

    # ATUALIZACOES
    $ui.btTrUpd.Add_Click({
        Rodar-Tarefa 'Atualizações' 'Consultando o Windows Update e os drivers (pode levar 1 minuto)…' ($comumTxt + 'Get-RelatorioAtualizacoes') $null {
            param($res)
            $itens = @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] })
            $pend = @($itens | Where-Object { $_.T -match '^Windows: \d+ atualiza' }).Count -gt 0
            if ($pend) {
                $ui.tfAcaoTxt.Text = 'Instalar agora'; $ui.btTfAcao.Visibility = 'Visible'
                $script:acaoTf = {
                    if (-not (Perguntar-Antes 'atualizar-windows' 'Atualizar o Windows' 'Baixa e instala as atualizações que o próprio Windows Update está oferecendo.' 'Drivers não entram aqui, e seus arquivos não são mexidos.' 'Pode levar alguns minutos e, no fim, o Windows pode pedir para reiniciar. Dá para continuar usando o PC enquanto isso.' 'Atualizar')) { return }
                    $script:updConsultado = $null
                    Rodar-Tarefa 'Atualizando o Windows…' 'Baixando e instalando. Pode continuar usando o PC.' ($comumTxt + 'Install-AtualizacoesWindows') $null {
                        param($res) Mostrar-Resultado @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Pronto.' $false
                    }
                }
            }
            Mostrar-Resultado $itens $(if ($pend) { 'Atualizar deixa o PC mais seguro e às vezes mais rápido.' } else { 'Nada urgente.' }) $false
        }
    })
    $ui.btTfAcao.Add_Click({ if ($script:acaoTf) { $a = $script:acaoTf; $script:acaoTf = $null; & $a } })

    # DUPLICADOS
    function Abrir-Duplicados($grupos) {
        $grupos = @($grupos | Where-Object { $_ -and $_.PSObject.Properties['Copias'] })
        if (-not $grupos.Count) { Mostrar-Resultado @([pscustomobject]@{ T = 'Nenhum arquivo duplicado nas suas pastas'; S = 'ok' }) 'Procurei em Área de trabalho, Documentos, Downloads, Imagens, Vídeos e Músicas.' $false; return }
        $sobra = ($grupos | Measure-Object Sobra -Sum).Sum
        $ui.stDpSub.Text = ('{0} arquivo(s) com cópias iguais  ·  {1} repetidos. Fica sempre o mais antigo; as cópias vão para a Lixeira (dá para recuperar).' -f $grupos.Count, (Tam-Txt $sobra))
        $ui.dpLista.Children.Clear(); $script:dpCbs = @()
        $i = 0
        foreach ($gr in @($grupos | Select-Object -First 40)) {
            if ($i -gt 0) { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Background = $win.Resources['Linha']; [void]$ui.dpLista.Children.Add($ln) }
            $g = New-Object Windows.Controls.Grid; $g.Margin = '0,9,0,9'
            foreach ($w in '*', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $(if ($w -eq 'Auto') { [Windows.GridLength]::Auto } else { New-Object Windows.GridLength 1, 'Star' }); [void]$g.ColumnDefinitions.Add($cd) }
            $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '0,0,10,0'
            $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = ('{0}   ·   {1} cópia(s)   ·   {2}' -f $gr.Nome, $gr.Copias.Count, (Tam-Txt $gr.Sobra)); $t1.FontSize = 14; $t1.Foreground = $pretoTxt; $t1.TextTrimming = 'CharacterEllipsis'
            $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = ('fica: ' + $gr.Fica.Replace($env:USERPROFILE, '~')); $t2.FontSize = 11.5; $t2.Foreground = $verde; $t2.TextTrimming = 'CharacterEllipsis'
            $t3 = New-Object Windows.Controls.TextBlock; $t3.Text = ('sai: ' + (($gr.Copias | ForEach-Object { $_.Replace($env:USERPROFILE, '~') }) -join '   |   ')); $t3.FontSize = 11.5; $t3.Foreground = $cinza; $t3.TextTrimming = 'CharacterEllipsis'
            $t2.ToolTip = $gr.Fica; $t3.ToolTip = ($gr.Copias -join "`n")
            [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$sp.Children.Add($t3)
            $cb = New-Object Windows.Controls.CheckBox; $cb.Style = $win.Resources['Alavanca']; $cb.Tag = $gr; $cb.IsChecked = $true
            $cb.Add_Click({ Atualizar-BotaoDup })
            [Windows.Controls.Grid]::SetColumn($cb, 1)
            [void]$g.Children.Add($sp); [void]$g.Children.Add($cb)
            [void]$ui.dpLista.Children.Add($g); $script:dpCbs += $cb
            $i++
        }
        Atualizar-BotaoDup
        Ir-Para 'pgDuplicados'
    }
    function Atualizar-BotaoDup {
        $n = 0; $s = 0; foreach ($c in $script:dpCbs) { if ($c.IsChecked) { $n += $c.Tag.Copias.Count; $s += $c.Tag.Sobra } }
        $ui.dpMoverTxt.Text = $(if ($n) { 'Mover {0} cópia(s) para a Lixeira  ·  {1}' -f $n, (Tam-Txt $s) } else { 'Nada selecionado' })
        $ui.btDpMover.IsEnabled = ($n -gt 0)
    }
    $ui.btTrDup.Add_Click({
        Rodar-Tarefa 'Arquivos duplicados' 'Comparando arquivos nas suas pastas (pode levar alguns minutos)…' ($comumTxt + 'Find-Duplicados') $null {
            param($res) Abrir-Duplicados $res
        }
    })
    $ui.btDpMover.Add_Click({
        $cam = @(); foreach ($c in $script:dpCbs) { if ($c.IsChecked) { $cam += $c.Tag.Copias } }
        if (-not $cam.Count) { return }
        if (-not (Perguntar-Antes 'duplicados' 'Mover cópias para a Lixeira' ('Move {0} cópia(s) repetida(s) para a Lixeira.' -f $cam.Count) 'O arquivo original de cada um continua onde está.' 'Nada é apagado de vez: se mudar de ideia, é só abrir a Lixeira e restaurar.' 'Mover')) { return }
        Rodar-Tarefa 'Movendo para a Lixeira…' 'Só as cópias. Dá para recuperar pela Lixeira.' ('param($c) ' + $comumTxt + 'Remove-Duplicados $c') $cam {
            param($res) Mostrar-Resultado @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Pronto.' $false
        }
    })
    $ui.btVoltarD.Add_Click({ Ir-Para 'pgInicio' })

    # outras ferramentas do Modo Trabalho
    $ui.btTrNav.Add_Click({ Rodar-Tarefa 'Navegadores' 'Medindo quanto os navegadores estão gastando…' ($comumTxt + 'Get-RelatorioNavegadores') $null { param($res) Mostrar-Resultado @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Medido agora.' $false } })
    $ui.btTrIni.Add_Click({ Abrir-Inicializacao })
    $ui.btTrSaude.Add_Click({ Rodar-Extra 'Saúde da bateria e do SSD' 'Lendo a bateria e o SSD…' 'Get-SaudeBateriaSsd' 'Só leitura: nada foi alterado.' })

    # MEU COMPUTADOR
    function Abrir-Computador([bool]$primeira = $false) {
        $tit = $(if ($primeira) { 'Conhecendo o seu computador' } else { 'Meu computador' })
        Rodar-Tarefa $tit 'Lendo processador, memória, placa de vídeo, disco e tela. Só leitura: nada é alterado.' ($comumTxt + 'Get-ResumoComputador -Novo') $null {
            param($res)
            $itens = @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] })
            if ($script:primeiraAbertura) { $ui.tfTitulo.Text = 'Prontinho!'; $ui.tfVoltarTxt.Text = 'Começar'; $script:primeiraAbertura = $false }
            Mostrar-Resultado $itens 'O kit usa isso para recomendar as configurações certas.' $false
            Aplicar-Perfil
        }
    }
    function Aplicar-Perfil {
        Enfileirar 'Get-PerfilComputador' $null {
            param($res)
            $p = @($res)[-1]; if (-not $p) { return }
            $script:pc = $p
            if ($p.RamGB -and $p.RamGB -lt 8 -and -not (Test-Path $ArqOpcoes)) { $script:op.Spotify = 'FECHAR' }
            Configurar-Ventoinhas
            if ($script:modoTeste -and -not $script:fichaFeita) {
                $script:fichaFeita = $true
                $gp = @($p.Gpus | ForEach-Object { $_.Nome + $(if ($_.Ok) { ' [ok]' } else { ' [com erro]' }) + ' driver ' + $_.Driver }) -join ' | '
                Log-Teste ('PC: ' + $p.Fabricante + ' ' + $p.Modelo + $(if ($p.Notebook) { ' (notebook)' } else { ' (desktop)' }))
                Log-Teste ('    ' + $p.Cpu + ' · ' + $p.Nucleos + '/' + $p.Threads + ' · RAM ' + $p.RamGB + ' GB ' + $p.RamMHz + ' MHz ' + $p.Pentes + ' pente(s)' + $(if ($p.DualChannel) { ' dual' } else { ' single' }))
                Log-Teste ('    placas de vídeo: ' + $gp + ' · principal: ' + $p.GpuPrincipal + ' · classe: ' + $p.ClasseNome)
                Log-Teste ('    ' + $p.DiscoTipo + ' ' + $p.DiscoGB + ' GB (' + $p.DiscoLivreGB + ' livres) · tela ' + $p.TelaLargura + 'x' + $p.TelaAltura + ' ' + $p.TelaHz + ' Hz · ' + $p.Windows)
                Log-Teste ('    controle Acer: ' + [bool]$p.AcerVentoinhas + ' · limite de carga: ' + [bool]$p.LimiteCarga + ' · escala da tela: ' + [int]($escalaTela * 100) + '% · animação a ' + $hzTela + ' quadros')
            }            if ($p.Modelo) { $ui.stSaudacao.Text = ($ui.stSaudacao.Text -replace '  ·  .*$', '') + '  ·  ' + $(if ($p.Fabricante -match 'Acer') { ($p.Modelo -replace '^AN515-\d+', 'Nitro 5') } else { $p.Modelo }) }
            if (-not $p.AcerVentoinhas) {
                # sem o controle da Acer: somem os cartoes e a alavanca que so funcionam nela
                foreach ($n in 'stFans', 'stAcer', 'stVent') { $c = $ui[$n]; while ($c -and $c -isnot [Windows.Controls.ContentControl]) { $c = $c.Parent }; if ($c) { $c.Visibility = 'Collapsed'; $c.Parent.Columns = 1; $c.Parent.Children[0].Margin = '0' } }
                $ui.swVent.IsChecked = $false; $ui.swVent.Parent.Visibility = 'Collapsed'
            }
            $ui.tkCpuNome.Text = [string]$p.Cpu; $ui.tkCpuNome.ToolTip = [string]$p.Cpu
            $ui.tkCpuNt.Text = ('{0} / {1}' -f $p.Nucleos, $p.Threads)
            $ui.tkRamTot.Text = ('{0} GB  ·  {1} pente(s)' -f $p.RamGB, $p.Pentes)
            $ui.tkRamVel.Text = $(if ($p.RamMHz) { '{0} MHz' -f $p.RamMHz } else { '—' })
            $ui.tkRamCanal.Text = $(if ($p.DualChannel) { 'Dual channel' } else { 'Single channel' })
            $ui.tkGpu.Text = $(if ($p.GpuPrincipal) { [string]$p.GpuPrincipal } elseif ($p.VideoBasico) { 'sem driver' } else { '—' }); $ui.tkGpu.ToolTip = [string]$p.GpuPrincipal
            $gp = @($p.Gpus | Where-Object { $_.Nome -eq $p.GpuPrincipal } | Select-Object -First 1)
            $ui.tkGpuDrv.Text = $(if ($gp.Count -and $gp[0].Driver) { [string]$gp[0].Driver } else { '—' })
            $ui.tkGpuDed.Text = $(if ($p.GpuDedicadaOk) { 'OK' } elseif ($p.GpuDedicadaDefeito) { 'com defeito (desligada)' } else { 'não tem' })
            if ($p.GpuDedicadaDefeito -and -not $p.GpuDedicadaOk) { $ui.tkGpuDed.Foreground = $laranja }
            $ui.tkTela.Text = ('{0}x{1} @ {2} Hz' -f $p.TelaLargura, $p.TelaAltura, $p.TelaHz)
            $ui.tkWin.Text = ([string]$p.Windows -replace '^Windows ', ''); $ui.tkWin.ToolTip = [string]$p.Windows
            $ui.tkDisco.Text = ('{0}  ·  {1}/{2} GB' -f $p.DiscoTipo, $p.DiscoLivreGB, $p.DiscoGB)
        }
    }
    Enfileirar 'Repair-JogoInterrompido' $null { param($r) if (@($r)[-1] -eq $true) { Mostrar-Msg 'O PC tinha desligado no meio de um jogo: ventoinhas e modo de volta ao normal.' } }
    $ui.btPc.Add_Click({ Abrir-Computador })
    $ui.btTrPc.Add_Click({ Abrir-Computador })

    # MEUS JOGOS
    function Abrir-Jogos {
        $ui.jgLista.Children.Clear(); $ui.cdValorant.Visibility = 'Collapsed'
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Procurando jogos instalados…'; $tb.Margin = '4,8'; $tb.Foreground = $cinza
        [void]$ui.jgLista.Children.Add($tb)
        $ui.stJgSub.Text = ' '
        Ir-Para 'pgJogos'
        Enfileirar 'Get-MeusJogos' $null {
            param($res)
            $jogos = @($res | Where-Object { $_ -and $_.PSObject.Properties['Dicas'] })
            $ui.jgLista.Children.Clear()
            $cl = $(if ($jogos.Count) { $jogos[0].Classe } else { 1 })
            $ui.stJgSub.Text = ('{0} jogo(s) no seu PC. Dicas ajustadas para ele: {1}.' -f $jogos.Count, @('', 'placa de vídeo integrada (básico)', 'intermediário', 'forte')[$cl])
            foreach ($j in $jogos) {
                $bul = (($j.Dicas | ForEach-Object { '•  ' + $_ }) -join "`n")
                if ($j.Aplicar -eq 'valorant') {
                    $ui.cdValorant.Visibility = 'Visible'; $ui.stValDicas.Text = $bul
                    $ui.imgVal.Source = $null; $im = Icone-App $j.Exe; if ($im -is [Windows.Controls.Image]) { $ui.imgVal.Source = $im.Source }
                    $win.Dispatcher.BeginInvoke([Action]{ Marcar-Res $script:valRes $false }, [Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
                    continue
                }
                $card = New-Object Windows.Controls.ContentControl; $card.Style = $win.Resources['Card']; $card.Margin = '0,0,0,12'
                $sp = New-Object Windows.Controls.StackPanel
                $g = New-Object Windows.Controls.Grid
                foreach ($w in 'Auto', '*', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $(if ($w -eq 'Auto') { [Windows.GridLength]::Auto } else { New-Object Windows.GridLength 1, 'Star' }); [void]$g.ColumnDefinitions.Add($cd) }
                $ic = Icone-App $j.Exe; $ic.Width = 40; $ic.Height = 40
                $tx = New-Object Windows.Controls.StackPanel; $tx.Margin = '11,0,0,0'; $tx.VerticalAlignment = 'Center'
                $n1 = New-Object Windows.Controls.TextBlock; $n1.Text = $j.Nome; $n1.FontSize = 14; $n1.FontWeight = 'SemiBold'; $n1.Foreground = $pretoTxt
                $n2 = New-Object Windows.Controls.TextBlock; $n2.Text = ('{0}  ·  {1}  ·  {2}' -f $j.Tipo, $j.Loja, $j.Origem); $n2.FontSize = 12; $n2.Foreground = $cinza
                [void]$tx.Children.Add($n1); [void]$tx.Children.Add($n2); [Windows.Controls.Grid]::SetColumn($tx, 1)
                [void]$g.Children.Add($ic); [void]$g.Children.Add($tx)
                if ($j.Aplicar -eq 'fortnite') {
                    $bt = New-Object Windows.Controls.Button; $bt.Style = $win.Resources['BtnCard']; $bt.Background = $win.Resources['Destaque']; $bt.BorderBrush = [Windows.Media.Brushes]::White
                    $bt.Padding = '14,8'; $bt.VerticalAlignment = 'Center'
                    $bl = New-Object Windows.Controls.TextBlock; $bl.Text = 'Aplicar no jogo'; $bl.Foreground = [Windows.Media.Brushes]::White; $bl.FontWeight = 'SemiBold'; $bt.Content = $bl
                    $bt.Add_Click({
                        $cod = $comumTxt + "if (Get-Process -Name 'FortniteClient-Win64-Shipping' -ErrorAction SilentlyContinue) { [pscustomobject]@{ T = 'Feche o Fortnite antes'; S = 'aviso' }; return }; " +
                               "& '" + (Join-Path $PastaScripts 'jogo-fortnite.ps1').Replace("'", "''") + "' -Ini (Get-ArqFortnite) *>&1 | ForEach-Object { `$s = ([string]`$_).Trim(); if (`$s) { [pscustomobject]@{ T = (`$s -replace '^Dica:\s*', ''); S = `$(if (`$s -match 'ERRO') { 'aviso' } elseif (`$s -match 'Backup|Atual:|Dica|Nada') { 'info' } else { 'ok' }) } } }"
                        Rodar-Tarefa 'Fortnite' 'Ajustando os arquivos do Fortnite…' $cod $null { param($res) Mostrar-Resultado @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Abra o Fortnite e confira.' $false }
                    })
                    [Windows.Controls.Grid]::SetColumn($bt, 2); [void]$g.Children.Add($bt)
                }
                [void]$sp.Children.Add($g)
                $d = New-Object Windows.Controls.TextBlock; $d.Text = $bul; $d.FontSize = 12.5; $d.Foreground = $cinza; $d.TextWrapping = 'Wrap'; $d.Margin = '51,10,0,0'; $d.LineHeight = 19
                [void]$sp.Children.Add($d)
                $card.Content = $sp
                [void]$ui.jgLista.Children.Add($card)
            }
            if (-not $jogos.Count) { $tb = New-Object Windows.Controls.TextBlock; $tb.Text = 'Não achei jogos da Steam, Epic, Riot ou Roblox neste PC.'; $tb.Margin = '4,8'; $tb.Foreground = $cinza; [void]$ui.jgLista.Children.Add($tb) }
            Animar-Entrada $ui.jgLista 40
            Ajustar-Posicao
        }
    }
    $ui.btMeusJogos.Add_Click({ Abrir-Jogos })
    $ui.btVoltarJ.Add_Click({ Ir-Para 'pgInicio' })
    Enfileirar '@(Get-MeusJogos).Count' $null { param($res) $n = @($res)[-1]; if ($n -gt 0) { $ui.stMeusJogosSub.Text = ('{0} jogos reconhecidos  ·  configuração ideal de cada um' -f $n) } }

    # PLACA DE VIDEO
    function Abrir-Gpu([string]$area) {
        $cod = "param(`$a) " + $comumTxt + "Get-RelatorioGpu `$a; [pscustomobject]@{ Pode = (Get-SituacaoGpu).Pode; Feito = (Test-Path `$ArqGpuBackup) }"
        Rodar-Tarefa 'Placa de vídeo' 'Vendo quais placas de vídeo o PC tem…' $cod $area {
            param($res)
            $itens = @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] })
            $st = @($res | Where-Object { $_ -and $_.PSObject.Properties['Pode'] })[-1]
            if ($st -and $st.Feito) {
                $ui.tfAcaoTxt.Text = 'Voltar como era'; $ui.btTfAcao.Visibility = 'Visible'
                $script:acaoTf = { Rodar-Tarefa 'Placa de vídeo' 'Desfazendo…' ($comumTxt + 'Undo-GpuPreferencias') $null { param($r) Mostrar-Resultado @($r | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Pronto.' $false } }
            } elseif ($st -and $st.Pode) {
                $ui.tfAcaoTxt.Text = 'Aplicar'; $ui.btTfAcao.Visibility = 'Visible'
                $script:areaGpu = $script:area
                $script:acaoTf = { Rodar-Tarefa 'Placa de vídeo' 'Escolhendo a placa de cada programa (com backup)…' ('param($a) ' + $comumTxt + 'Set-GpuPreferencias $a') $(if ($script:areaGpu -eq 'TRABALHO') { 'Trabalho' } else { 'Jogos' }) { param($r) Mostrar-Resultado @($r | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Pronto.' $false } }
            }
            Mostrar-Resultado $itens $(if ($st -and $st.Pode) { 'Nada muda até você clicar em Aplicar.' } else { 'Só leitura: nada foi alterado.' }) $false
        }
    }
    $ui.btJgGpu.Add_Click({ Abrir-Gpu 'Jogos' })
    $ui.btTrGpu.Add_Click({ Abrir-Gpu 'Trabalho' })
    $ui.btTrRest.Add_Click({ $ui.btRestaurar.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })

    # CARTOES CLICAVEIS: mouse em cima = realce azul + leve subida
    function Tornar-Clicavel([string]$nomeValor, [string]$dica, [scriptblock]$acao) {
        $c = $ui[$nomeValor]
        while ($c -and $c -isnot [Windows.Controls.ContentControl]) { $c = $c.Parent }
        if (-not $c) { return }
        $c.Cursor = [Windows.Input.Cursors]::Hand; $c.ToolTip = $dica; $c.Tag = $acao
        $tt = New-Object Windows.Media.TranslateTransform; $c.RenderTransform = $tt
        $c.Add_MouseEnter({ param($s, $e) Animar $s.RenderTransform $propY $subirHover 160 })
        $c.Add_MouseLeave({ param($s, $e) Animar $s.RenderTransform $propY 0 220 })
        $c.Add_MouseLeftButtonUp({ param($s, $e) if (-not $script:tarefa) { & $s.Tag } })
    }
    function Abrir-Relatorio([string]$titulo, [string]$carregando, [string]$chamada, [string]$final) {
        $script:finalRel = $final
        Rodar-Tarefa $titulo $carregando ($comumTxt + 'Add-Type -AssemblyName System.Windows.Forms; ' + $chamada) $null {
            param($res) Mostrar-Resultado @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] }) $script:finalRel $false
        }
    }
    function Abrir-Drivers {
        $cod = $comumTxt + "`$a = @(); try { `$a = @(Get-AtualizacoesDrivers) } catch { }; [pscustomobject]@{ Atu = `$a; Rel = @(Get-RelatorioDrivers) }"
        Rodar-Tarefa 'Drivers' 'Procurando drivers novos no Windows Update (pode levar 1 minuto)…' $cod $null {
            param($res)
            $d = @($res | Where-Object { $_ -and $_.PSObject.Properties['Atu'] })[-1]
            $atu = @($d.Atu | Where-Object { $_ }); $rel = @($d.Rel | Where-Object { $_ -and $_.T })
            $ui.drLista.Children.Clear(); $script:drCbs = @()
            $velhos = @($rel | Where-Object { $_.S -eq 'aviso' }).Count
            $livres = @($atu | Where-Object { -not $_.Bloqueado }).Count
            $ui.stDrSub.Text = $(if ($livres) { "Achei $livres driver(es) mais novo(s) para o seu PC. Escolha e clique em Instalar (cria um ponto de restauração antes)." }
                                 elseif ($velhos) { "Nenhum driver mais novo no Windows Update agora. Os marcados como antigos já são a última versão que o fabricante publicou: não há o que instalar." }
                                 else { 'Tudo em dia: nenhum driver novo e nenhum com problema.' })
            function Linha-Dr([string]$t1, [string]$t2, $cor2, $cb) {
                if ($ui.drLista.Children.Count) { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Background = $win.Resources['Linha']; [void]$ui.drLista.Children.Add($ln) }
                $g = New-Object Windows.Controls.Grid; $g.Margin = '0,9,0,9'
                foreach ($w in '*', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $(if ($w -eq 'Auto') { [Windows.GridLength]::Auto } else { New-Object Windows.GridLength 1, 'Star' }); [void]$g.ColumnDefinitions.Add($cd) }
                $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '0,0,10,0'
                $a = New-Object Windows.Controls.TextBlock; $a.Text = $t1; $a.FontSize = 14; $a.Foreground = $pretoTxt; $a.TextTrimming = 'CharacterEllipsis'
                $b = New-Object Windows.Controls.TextBlock; $b.Text = $t2; $b.FontSize = 12; $b.Foreground = $cor2; $b.TextWrapping = 'Wrap'
                [void]$sp.Children.Add($a); [void]$sp.Children.Add($b); [void]$g.Children.Add($sp)
                if ($cb) { [Windows.Controls.Grid]::SetColumn($cb, 1); [void]$g.Children.Add($cb) }
                [void]$ui.drLista.Children.Add($g)
            }
            foreach ($x in $atu) {
                $cb = $null
                if (-not $x.Bloqueado) { $cb = New-Object Windows.Controls.CheckBox; $cb.Style = $win.Resources['Alavanca']; $cb.Tag = $x; $cb.IsChecked = (-not $x.Aviso); $cb.Add_Click({ Atualizar-BotaoDr }); $script:drCbs += $cb }
                $sub = ('{0}  ·  versão de {1}' -f $x.Fab, $x.Data) + $(if ($x.Bloqueado) { "`n" + $x.Motivo } elseif ($x.Aviso) { "`n" + $x.Aviso } else { '' })
                Linha-Dr ('Novo: ' + $x.Nome) $sub $(if ($x.Bloqueado -or $x.Aviso) { $laranja } else { $cinza }) $cb
            }
            foreach ($r in $rel) { if ($r.S -ne 'info' -or $r.T -match 'defeito') { Linha-Dr $r.T $(if ($r.S -eq 'aviso') { 'antigo, mas sem versão nova no Windows Update (veja no site do fabricante do PC)' } else { 'informação' }) $cinza $null } }
            Atualizar-BotaoDr
            Ir-Para 'pgDrivers'
        }
    }
    function Atualizar-BotaoDr {
        $n = @($script:drCbs | Where-Object { $_.IsChecked }).Count
        $ui.drInstalarTxt.Text = $(if ($n) { "Instalar $n driver(es)" } else { 'Nada para instalar' }); $ui.btDrInstalar.IsEnabled = ($n -gt 0)
    }
    $ui.btDrInstalar.Add_Click({
        $ids = @($script:drCbs | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag.Id })
        if (-not $ids.Count) { return }
        if (-not (Perguntar-Antes 'drivers' 'Instalar drivers' ('Instala {0} driver(es) oficiais pelo Windows Update.' -f $ids.Count) 'Antes, o Orbis cria um ponto de restauração do Windows, para dar para voltar se algo não agradar.' 'Durante a instalação a tela pode piscar uma vez, e no fim o Windows pode pedir para reiniciar. É normal.' 'Instalar')) { return }
        Rodar-Tarefa 'Instalando drivers…' 'Baixando e instalando pelo Windows Update.' ('param($i) ' + $comumTxt + 'Install-AtualizacoesDrivers $i') $ids {
            param($res) Mostrar-Resultado @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Pronto.' $false
        }
    })
    $ui.btVoltarDr.Add_Click({ Ir-Para 'pgInicio'; Atualizar-Trabalho })
    Tornar-Clicavel 'stPerfil' 'Ver detalhes de energia' { Abrir-Relatorio 'Energia' 'Lendo plano de energia e modo Acer…' 'Get-RelatorioEnergia' 'Troque o perfil logo abaixo, em Perfil de energia.' }
    Tornar-Clicavel 'stTomada' 'Ver saúde da bateria' { Rodar-Extra 'Bateria e SSD' 'Lendo a bateria e o SSD…' 'Get-SaudeBateriaSsd' 'Só leitura: nada foi alterado.' }
    Tornar-Clicavel 'stRam' 'Ver o que mais gasta memória' { Abrir-Relatorio 'Memória' 'Vendo quem gasta mais memória…' "Get-TopProcessos 'RAM'" 'Medido agora.' }
    Tornar-Clicavel 'stTemp' 'Ver o que mais pesa no processador' { Abrir-Relatorio 'Processador' 'Medindo o processador…' "Get-TopProcessos 'CPU'" 'Medido agora.' }
    Tornar-Clicavel 'stCpu' 'Ver o que mais pesa no processador' { Abrir-Relatorio 'Processador' 'Medindo o processador…' "Get-TopProcessos 'CPU'" 'Medido agora.' }
    foreach ($n in 'stFans', 'stAcer', 'stVent') { Tornar-Clicavel $n 'Ver energia e ventoinhas' { Abrir-Relatorio 'Energia' 'Lendo plano de energia e modo Acer…' 'Get-RelatorioEnergia' 'Ventoinhas: use os botões em Ventoinhas.' } }
    Tornar-Clicavel 'tkCpuNome' 'Ver o reconhecimento completo do PC' { Abrir-Computador }
    # Trabalho
    Tornar-Clicavel 'stTrUpd' 'Ver as atualizações do Windows' { $ui.btTrUpd.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
    Tornar-Clicavel 'stTrDrv' 'Ver quais drivers precisam de atenção' { Abrir-Drivers }
    Tornar-Clicavel 'stTrDisco' 'Liberar espaço' { Abrir-Faxina }
    Tornar-Clicavel 'stTrLixo' 'Ver e limpar o lixo' { Abrir-Faxina }

    # FERRAMENTAS NOVAS
    $ui.btRaioX.Add_Click({ Abrir-Relatorio 'Raio-X do PC' 'Olhando o que está pesando agora (processador, memória, disco, calor, energia)…' 'Get-RaioX' 'Sentiu o PC lento? Rode o Raio-X na hora: ele mostra o motivo daquele momento.' })
    $ui.btRaioXT.Add_Click({ $ui.btRaioX.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
    $ui.btTrGrandes.Add_Click({ Abrir-Relatorio 'Arquivos grandes' 'Procurando os maiores arquivos nas suas pastas (só leitura)…' 'Get-ArquivosGrandes' 'O Orbis não apaga nada aqui: você decide o que fazer com cada arquivo.' })
    $ui.btTrReparar.Add_Click({
        if (Perguntar-Antes 'reparar' 'Reparar o Windows' 'Usa as ferramentas oficiais da Microsoft (DISM e SFC) para conferir os arquivos do sistema e consertar os que estiverem estragados.' 'Seus arquivos, fotos e programas não são mexidos.' 'Leva de 10 a 30 minutos e usa a internet. Pode continuar usando o PC enquanto isso.' 'Começar') { Abrir-Relatorio 'Reparar o Windows' 'Conferindo os arquivos do Windows (10 a 30 minutos; pode usar o PC enquanto isso)…' 'Invoke-RepararWindows' 'Pronto. Reinicie para terminar.' }
    })
    $ui.btTrPlacar.Add_Click({ Abrir-Relatorio 'Placar do PC' 'Medindo processador e disco (uns 10 segundos)…' 'Invoke-Placar' 'Rode antes e depois de otimizar para ver a diferença real.' })
    $ui.btPlacar.Add_Click({ $ui.btTrPlacar.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
    $ui.btAquec.Add_Click({
        if (Perguntar-Antes 'teste-calor' 'Teste de calor' 'Deixa o processador trabalhando no máximo por 40 segundos e mede se ele perde velocidade por calor.' 'É como abrir um jogo pesado por um instante: nada é alterado no PC.' 'As ventoinhas vão acelerar e fazer barulho durante o teste. Se for notebook, deixe na tomada.' 'Começar') { Abrir-Relatorio 'Teste de calor' 'Processador em carga total por 40 s, medindo velocidade e temperatura…' 'Test-Aquecimento 40' 'Se perdeu velocidade por calor, limpeza das ventoinhas resolve na maioria das vezes.' }
    })

    # CONFIGURACOES
    function Marcar-Config([bool]$anim) {
        $c = $script:cfg
        Mover-Pilula $ui.thCfArea $ui.trkCfArea $(switch ($c.Abrir) { 'JOGOS' { 1 } 'TRABALHO' { 2 } 'AMBOS' { 3 } default { 0 } }) 4 $anim
        Mover-Pilula $ui.thCfTema $ui.trkCfTema $(switch ($c.Tema) { 'CLARO' { 1 } 'WINDOWS' { 2 } default { 0 } }) 3 $anim
    }
    function Mudar-Config([string]$k, $v) { $script:cfg.$k = $v; Salvar-Config; Marcar-Config $true }
    function Abrir-Config {
        $c = $script:cfg
        $ui.swCfAnim.IsChecked = [bool]$c.Anim; $ui.swCfEco.IsChecked = [bool]$c.Eco; $ui.swCfDicas.IsChecked = [bool]$c.Dicas; $ui.swCfAvisos.IsChecked = [bool]$c.Avisos; $np = @($c.Pular).Count; $ui.stCfAvisos.Text = 'uma janelinha diz o que vai acontecer antes de limpar, instalar ou restaurar' + $(if ($np) { ' (' + $np + ' pulada(s): desligue e ligue para ver todas de novo)' } else { '' })
        $ac = Join-Path $PastaBackup 'termos-aceitos.txt'
        $ui.stCfTermos.Text = $(if (Test-Path $ac) { 'Termos de uso aceitos em ' + ((Get-Content $ac -TotalCount 1) -replace '^aceito ', '') } else { 'Termos de uso ainda não aceitos' })
        $ui.stCfVersao.Text = 'Orbis 1.0  ·  criado por Nícolas Regauer de Souza  ·  todos os direitos reservados'
        Ir-Para 'pgConfig'
        [void]$win.Dispatcher.BeginInvoke([Action]{ Marcar-Config $false }, [Windows.Threading.DispatcherPriority]::Loaded)
        Conferir-Integridade
    }
    function Conferir-Integridade {
        $ui.stCfInteg.Text = 'Conferindo os arquivos do Orbis…'; $ui.stCfInteg.Foreground = $pretoTxt
        Enfileirar 'Test-Integridade' $null {
            param($res)
            $x = @($res | Where-Object { $_ -and $_.PSObject.Properties['Ok'] })[-1]
            if ($x.Ok) { $ui.stCfInteg.Text = '✓  Arquivos do Orbis originais: nenhum código foi alterado'; $ui.stCfInteg.Foreground = $verde }
            elseif ($x.Msg -eq 'sem lista de assinaturas') { $ui.stCfInteg.Text = 'Sem lista de assinaturas para comparar'; $ui.stCfInteg.Foreground = $laranja }
            else { $ui.stCfInteg.Text = '⚠  Código alterado desde a versão original: ' + ($x.Alterados -join ', ') + '. Se não foi você, baixe o Orbis de novo do GitHub oficial.'; $ui.stCfInteg.Foreground = $laranja }
        }
    }
    # IMPACTO ALTO
    function Linha-Impacto([string]$nome, [string]$ganho, [string]$risco, [string]$motivo, $controle, [bool]$fora = $false, [string]$nivel = '') {
        if ($ui.ipLista.Children.Count) { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Background = $win.Resources['Linha']; [void]$ui.ipLista.Children.Add($ln) }
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,12,0,12'
        foreach ($w in '*', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $(if ($w -eq 'Auto') { [Windows.GridLength]::Auto } else { New-Object Windows.GridLength 1, 'Star' }); [void]$g.ColumnDefinitions.Add($cd) }
        $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '0,0,18,0'; $sp.VerticalAlignment = 'Center'
        foreach ($l in @(@($nome, 14.5, $pretoTxt), @($ganho, 12.5, $(if ($fora) { $cinza } else { $verde })), @($risco, 12.5, $laranja), @($motivo, 12.5, $cinza))) {
            if (-not $l[0]) { continue }
            $t = New-Object Windows.Controls.TextBlock; $t.Text = $l[0]; $t.FontSize = $l[1]; $t.Foreground = $l[2]; $t.TextWrapping = 'Wrap'; if ($sp.Children.Count) { $t.Margin = '0,3,0,0' }
            if ($nivel -and -not $fora -and -not $sp.Children.Count) { $wp = New-Object Windows.Controls.WrapPanel; $sl = Selo-Risco $nivel; $sl.Margin = '10,0,0,0'; [void]$wp.Children.Add($t); [void]$wp.Children.Add($sl); [void]$sp.Children.Add($wp) } else { [void]$sp.Children.Add($t) }
        }
        [void]$g.Children.Add($sp)
        if ($controle) { $controle.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($controle, 1); [void]$g.Children.Add($controle) }
        [void]$ui.ipLista.Children.Add($g)
    }
    function Maiuscula([string]$t) { if ($t) { $t.Substring(0, 1).ToUpper() + $t.Substring(1) } }
    function Abrir-Impacto {
        $ui.ipTitulo.Text = 'Impacto alto'; $ui.btIpAcao.Visibility = 'Collapsed'
        $ui.ipSub.Text = 'Rendem mais, mas têm um preço. Antes de aplicar, o Orbis explica o que pode dar errado. O que não serve para o seu PC aparece sem botão.'
        $ui.ipLista.Children.Clear(); $script:ipCarrega = $true; Linha-Impacto 'Conferindo o seu PC…' '' '' '' $null
        Ir-Para 'pgImpacto'
        Enfileirar 'Get-Impactos' $null {
            param($res)
            if ($script:pagina -ne 'pgImpacto') { return }
            $ui.ipLista.Children.Clear()
            foreach ($i in @($res | Where-Object { $_ -and $_.PSObject.Properties['Ganho'] })) {
                $c = $null
                if (-not $i.Motivo) {
                    if ($i.Tipo -eq 'alavanca') { $c = New-Object Windows.Controls.CheckBox; $c.Style = $win.Resources['Alavanca']; $c.IsChecked = $i.Ligado; $c.Add_Click({ $v = [bool]$this.IsChecked; $this.IsChecked = -not $v; Pedir-Impacto $this.Tag $v }) }
                    else { $c = New-Object Windows.Controls.Button; $c.Style = $win.Resources['BtnCard']; $c.Padding = '14,7'; $c.Content = $(if ($i.Id -eq 'Apps') { 'Escolher' } else { 'Limpar' }); $c.Add_Click({ if ($this.Tag.Id -eq 'Apps') { $script:ipApps = $this.Tag; Abrir-Apps } else { Pedir-Impacto $this.Tag $true } }) }
                    $c.Tag = $i
                }
                if ($i.Motivo) { Linha-Impacto $i.Nome '' '' (Maiuscula $i.Motivo) $null $true }
                else { Linha-Impacto $i.Nome ('Benefício: ' + $i.Ganho) ('Malefício: ' + $i.Risco) $i.Nota $c $false $i.Nivel }
            }
            Animar-Entrada $ui.ipLista 25; Ajustar-Posicao
        }
    }
    function Pedir-Impacto($i, [bool]$ligar) {
        if ($ligar) {
            $volta = $(if ($i.Tipo -eq 'alavanca') { 'Tem volta: é só desligar aqui, ou usar Restaurar.' } else { 'Não tem volta. Seus documentos e programas não são tocados.' })
            if (-not (Perguntar-Antes ('risco-' + $i.Id) ($i.Nome + '?') '' '' $volta 'Quero assim mesmo' -Sempre -Risco $i)) { return }
        }
        Rodar-Tarefa $i.Nome $(if ($i.Id -in 'Compactar', 'Componentes') { 'Pode levar até 30 minutos. Não desligue o PC.' } else { 'Aplicando e conferindo…' }) ('param($a) ' + $comumTxt + 'Set-Impacto $a[0] $a[1]') @($i.Id, $ligar) {
            param($res)
            $itens = @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] })
            $ui.tfTitulo.Text = $(if (@($itens | Where-Object { $_.S -eq 'aviso' }).Count) { 'Veja os avisos' } else { 'Feito' })
            Mostrar-Resultado $itens 'Conferido no Windows depois de aplicar.' $false
        }
    }
    function Abrir-Apps {
        $ui.ipTitulo.Text = 'Apps que vieram com o Windows'; $ui.ipSub.Text = 'Marque os que você não usa. O que estiver salvo dentro do app se perde.'
        $ui.ipLista.Children.Clear(); $script:ipCbs = @(); $ui.ipAcaoTxt.Text = 'Remover os marcados'; $ui.btIpAcao.Visibility = 'Visible'
        Enfileirar 'Get-AppsDeFabrica' $null {
            param($res)
            foreach ($a in @($res | Where-Object { $_ -and $_.PSObject.Properties['Id'] })) { $c = New-Object Windows.Controls.CheckBox; $c.Style = $win.Resources['Alavanca']; $c.Tag = $a.Id; $script:ipCbs += $c; Linha-Impacto $a.Nome '' '' '' $c }
            Ajustar-Posicao
        }
    }
    $ui.btIpAcao.Add_Click({
        $ids = @($script:ipCbs | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag }); if (-not $ids.Count) { return }
        if (-not (Perguntar-Antes 'risco-apps' ('Remover {0} app(s)?' -f $ids.Count) '' '' 'Dá para instalar de novo pela Microsoft Store.' 'Remover' -Sempre -Risco $script:ipApps)) { return }
        Rodar-Tarefa 'Removendo apps' 'Removendo e conferindo um por um…' ('param($a) ' + $comumTxt + 'Remove-AppsDeFabrica $a') $ids { param($res) $ui.tfTitulo.Text = 'Pronto'; Mostrar-Resultado @($res | Where-Object { $_ -and $_.PSObject.Properties['T'] }) 'Conferido depois de remover.' $false }
    })
    $ui.btVoltarX.Add_Click({ if ($ui.btIpAcao.Visibility -eq 'Visible') { Abrir-Impacto } else { Ir-Para 'pgInicio' } })

    # MODO TRABALHO, INTERNET E TEMPO DE LIGAR
    function Ir-Trabalhar {
        if (-not (Perguntar-Antes 'modo-trabalho' 'Vou trabalhar' 'Volta a energia e as ventoinhas ao normal e fecha a Steam, a Epic e o Riot Client, se estiverem abertos.' 'Navegador, documentos e os outros programas continuam abertos.' 'Se um jogo estiver baixando na Steam ou na Epic, o download pausa.' 'Começar')) { return }
        Abrir-Relatorio 'Vou trabalhar' 'Deixando o PC leve e silencioso…' 'Set-ModoTrabalho' 'Conferido depois de aplicar.'
    }
    function Ver-Internet {
        if (-not (Perguntar-Antes 'dns' 'Internet mais rápida' 'Mede quanto o seu PC demora para achar os sites e compara com Cloudflare, Google e Quad9. Só troca se um deles for bem mais rápido.' 'Restaurar volta o que era.' 'Se trocar, a empresa escolhida passa a receber o nome dos sites que você abre, no lugar do seu provedor. FPS e ping não mudam.' 'Medir')) { return }
        Abrir-Relatorio 'Internet' 'Medindo os servidores (uns 20 segundos)…' 'Set-DnsRapido' 'Medido agora, na sua rede.'
    }
    function Ver-TempoDeLigar { Abrir-Relatorio 'Tempo de ligar' 'Lendo o que o Windows anotou…' 'Get-TempoDeLigar' 'Medido pelo próprio Windows a cada vez que o PC liga.' }
    $ui.btTrModo.Add_Click({ Ir-Trabalhar }); $ui.btAmTrab.Add_Click({ Ir-Trabalhar }); $ui.btAmJogar.Add_Click({ Abrir-Preparar })
    $ui.btTrDns.Add_Click({ Ver-Internet }); $ui.btTrLigar.Add_Click({ Ver-TempoDeLigar }); $ui.btAmLigar.Add_Click({ Ver-TempoDeLigar })
    foreach ($b in 'btImpacto', 'btTrImpacto', 'btAmImpacto') { $ui[$b].Add_Click({ Abrir-Impacto }) }
    $script:atalhos = @{ btAmFaxina = 'btFaxina'; btAmRaio = 'btRaioX'; btAmMeus = 'btMeusJogos'; btAmUpd = 'btTrUpd'; btAmIni = 'btInicio'; btAmRest = 'btRestaurar' }
    foreach ($b in $script:atalhos.Keys) { $ui[$b].Tag = $script:atalhos[$b]; $ui[$b].Add_Click({ $ui[[string]$this.Tag].RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }) }

    $ui.btConfig.Add_Click({ Abrir-Config }); $ui.btTrConfig.Add_Click({ Abrir-Config })
    $ui.btVoltarC.Add_Click({ Ir-Para 'pgInicio'; if ($script:area -ne 'JOGOS') { Atualizar-Trabalho } })
    $ui.cfPerg.Add_Click({ Mudar-Config 'Abrir' 'PERGUNTAR' }); $ui.cfJog.Add_Click({ Mudar-Config 'Abrir' 'JOGOS' }); $ui.cfTrab.Add_Click({ Mudar-Config 'Abrir' 'TRABALHO' }); $ui.cfAmb.Add_Click({ Mudar-Config 'Abrir' 'AMBOS' })
    $ui.cfEsc.Add_Click({ Mudar-Config 'Tema' 'ESCURO'; if (-not $script:escuroAgora) { Trocar-Tema } })
    $ui.cfCla.Add_Click({ Mudar-Config 'Tema' 'CLARO'; if ($script:escuroAgora) { Trocar-Tema } })
    $ui.cfWin.Add_Click({ Mudar-Config 'Tema' 'WINDOWS'; if ((Tema-Windows) -ne $script:escuroAgora) { Trocar-Tema } })
    $ui.swCfAnim.Add_Click({ $script:cfg.Anim = [bool]$ui.swCfAnim.IsChecked; $script:semAnim = $pcSemAceleracao -or -not $script:cfg.Anim; Salvar-Config })
    $ui.swCfEco.Add_Click({ $script:cfg.Eco = [bool]$ui.swCfEco.IsChecked; $timer.Interval = [TimeSpan]::FromSeconds($(if ($script:cfg.Eco) { 15 } else { 5 })); Salvar-Config })
    $ui.swCfAvisos.Add_Click({ $script:cfg.Avisos = [bool]$ui.swCfAvisos.IsChecked; if ($script:cfg.Avisos) { $script:cfg.Pular = @(); $ui.stCfAvisos.Text = 'uma janelinha diz o que vai acontecer antes de limpar, instalar ou restaurar' }; Salvar-Config })
    $ui.swCfDicas.Add_Click({ $script:cfg.Dicas = [bool]$ui.swCfDicas.IsChecked; [Windows.Controls.ToolTipService]::SetIsEnabled($win, $script:cfg.Dicas); Salvar-Config })
    $ui.btCfTermos.Add_Click({ Abrir-Termos })
    $ui.btCfGuia.Add_Click({ try { Start-Process notepad.exe (Join-Path $PastaKit 'COMO-USAR.txt') } catch { } })
    $ui.btCfPasta.Add_Click({ try { Start-Process explorer.exe $PastaKit } catch { } })
    $ui.btCfPc.Add_Click({ Abrir-Computador })
    $ui.btCfInteg.Add_Click({ Conferir-Integridade })
    $ui.btCfRest.Add_Click({ $ui.btRestaurar.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
    [Windows.Controls.ToolTipService]::SetIsEnabled($win, [bool]$script:cfg.Dicas)

    # TERMOS DE USO: aceitar na primeira vez
    function Abrir-Termos { try { Start-Process notepad.exe (Join-Path $PastaKit 'TERMOS-DE-USO.txt') } catch { } }
    $ArqAceite = Join-Path $PastaBackup 'termos-aceitos.txt'
    $script:termosOk = Test-Path $ArqAceite
    if (-not $script:termosOk) {
        $ui.pnlTermos.Visibility = 'Visible'; $ui.pnlLembrar.Visibility = 'Collapsed'
    }
    $ui.btLerTermos.Add_Click({ Abrir-Termos })
    # TELA DE ENTRADA
    $arqPc = Join-Path $PastaBackup 'computador.json'
    try {
        if (Test-Path $arqPc) { $pj = Get-Content $arqPc -Raw -Encoding UTF8 | ConvertFrom-Json; $ui.stVersaoPc.Text = ('{0} {1}: {2}' -f $pj.Fabricante, $pj.Modelo, ([string]$pj.ClasseNome).ToLower()).Trim() }
        else { $ui.stVersaoPc.Text = 'Primeira vez aqui: vou conhecer o seu computador (só leitura)' }
    } catch { }
    $script:destinos = [ordered]@{
        TRABALHO = @{ B = 'esTrabalho'; X = 115.0; Y = 159.0; G = 144.3; D = 'Limpeza, atualizações, arquivos repetidos e navegador mais leve. O PC fica frio e silencioso.' }
        AMBOS    = @{ B = 'esAmbos'; X = 330.0; Y = 197.0; G = 90.0; D = 'Dois botões na mesma tela: um prepara o PC para jogar, o outro devolve tudo para o trabalho.' }
        JOGOS    = @{ B = 'esJogos'; X = 545.0; Y = 159.0; G = 35.7; D = 'Prepara o PC em um clique, reconhece seus jogos e mostra a melhor configuração de cada um.' }
    }
    $script:destino = $null
    function Focar-Destino([string]$a, [bool]$anim = $true) {
        if ($script:destino -eq $a) { return }
        $de = $(if ($script:destino) { $script:destinos[$script:destino] } else { $null }); $pa = $script:destinos[$a]
        foreach ($k in $script:destinos.Keys) { $s = $ui[$script:destinos[$k].B].RenderTransform; $v = $(if ($k -eq $a) { 1.07 } else { 1 }); Animar $s $propSX $v 220; Animar $s $propSY $v 220 }
        $t = $ui.enAnel.RenderTransform
        if ($de -and $anim -and -not $script:semAnim) {
            $f = New-Object Windows.Media.PathFigure; $f.StartPoint = New-Object Windows.Point $de.X, $de.Y
            $pl = New-Object Windows.Media.PolyLineSegment
            foreach ($i in 1..24) { $g = ($de.G + ($pa.G - $de.G) * $i / 24) * [Math]::PI / 180; [void]$pl.Points.Add((New-Object Windows.Point (330 + 265 * [Math]::Cos($g)), (105 + 92 * [Math]::Sin($g)))) }
            [void]$f.Segments.Add($pl); $pg = New-Object Windows.Media.PathGeometry; [void]$pg.Figures.Add($f); $pg.Freeze()
            foreach ($e in @(@('X', [Windows.Media.TranslateTransform]::XProperty), @('Y', [Windows.Media.TranslateTransform]::YProperty))) {
                $an = New-Object Windows.Media.Animation.DoubleAnimationUsingPath; $an.PathGeometry = $pg; $an.Source = $e[0]; $an.DecelerationRatio = 0.7
                $an.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(420)); $t.BeginAnimation($e[1], $an)
            }
        } else { $t.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $null); $t.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $null); $t.X = $pa.X; $t.Y = $pa.Y }
        $script:destino = $a
        Animar $ui.enAnel $propOp 1 200
        $ui.stEnDesc.Text = $pa.D
    }
    foreach ($k in $script:destinos.Keys) {
        $b = $ui[$script:destinos[$k].B]; $b.Tag = $k; $b.RenderTransform = New-Object Windows.Media.ScaleTransform 1, 1
        $b.Add_MouseEnter({ Focar-Destino $this.Tag }); $b.Add_GotKeyboardFocus({ Focar-Destino $this.Tag })
        $b.Add_Click({ Escolher-Destino $this.Tag })
    }
    function Escolher-Destino([string]$a) {
        if (-not $script:termosOk) {
            if (-not $ui.cbTermos.IsChecked) { $ui.stEnDesc.Text = 'Falta um passo: aceite os Termos de Uso aqui embaixo.'; $ui.stTermos.Foreground = $laranja; [void]$ui.cbTermos.Focus(); return }
            try { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; Set-Content $ArqAceite ('aceito ' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + ' (versão 1.0 dos termos)') -Encoding UTF8; $script:termosOk = $true; $ui.pnlTermos.Visibility = 'Collapsed' } catch { }
        }
        if ($ui.cbLembrar.IsChecked) { $script:cfg.Abrir = $a; Salvar-Config }
        Entrar-Area $a
    }
    function Entrar-Area([string]$a) {
        Set-Area $a $false
        Ir-Para 'pgInicio'
        $st = New-Object Windows.Media.ScaleTransform 0.4, 0.4, 24, 24
        $ui.imgIcone.RenderTransform = $st
        Animar $st $propSX 1 650 60 $mola; Animar $st $propSY 1 650 60 $mola
        Mover-Pilula $ui.thModo $ui.trkModo $(if ($script:modoHub -eq 'AVANCADO') { 1 } else { 0 }) 2 $false
        Atualizar
        if ($script:primeiraAbertura) { Abrir-Computador $true }
    }

    $script:primeiraAbertura = -not (Test-Path (Join-Path $PastaBackup 'computador.json'))
    $script:area = 'JOGOS'
    try { $sa = (Get-Content $ArqArea -Raw -ErrorAction Stop).Trim(); if ($sa -in 'TRABALHO', 'AMBOS') { $script:area = $sa } } catch { }
    Mostrar-Area
    Fundo-Area $script:area

    $modoIni = 'BASICO'
    if (Test-Path $ArqModoHub) { if ((Get-Content $ArqModoHub -Raw).Trim() -eq 'AVANCADO') { $modoIni = 'AVANCADO' } }
    $script:modoHub = $modoIni
    $ui.pnlAvancado.Visibility = $(if ($modoIni -eq 'AVANCADO') { 'Visible' } else { 'Collapsed' })
    $win.MaxHeight = [System.Windows.SystemParameters]::WorkArea.Height
    if ((Test-Path (Join-Path $PastaBackup 'termos-aceitos.txt')) -and -not $script:primeiraAbertura) {
        if ($script:cfg.Abrir -in 'JOGOS', 'TRABALHO', 'AMBOS') {
            $script:voltarPara = 'INICIO'; $script:area = $script:cfg.Abrir
            Mostrar-Area
            Fundo-Area $script:area
        }
    }
    $inicioDireto = ($script:voltarPara -eq 'INICIO')
    if ($inicioDireto) { $ui.pgEntrada.Visibility = 'Collapsed'; $ui.pgInicio.Visibility = 'Visible'; $script:pagina = 'pgInicio'; foreach ($c in $ui.pgInicio.Children) { $c.Opacity = 0 } }
    else { $script:pagina = 'pgEntrada'; foreach ($c in $ui.enEscolha.Children) { $c.Opacity = 0 } }

    # Status a cada 5 s; parado quando a janela esta minimizada
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromSeconds($(if ($script:cfg.Eco) { 15 } else { 5 }))
    $timer.Add_Tick({ Atualizar })
    $win.Add_StateChanged({ if ($win.WindowState -eq 'Minimized') { $timer.Stop() } else { Atualizar; $timer.Start() } })
    if ($script:modoTeste) {
        $win.Title += '  (versão de teste)'
        $script:textoDe = {
            param($el)
            $achados = New-Object System.Collections.ArrayList
            $pilha = New-Object System.Collections.Queue; $pilha.Enqueue($el)
            while ($pilha.Count -and $achados.Count -lt 2) {
                $x = $pilha.Dequeue()
                if ($x -is [Windows.Controls.TextBlock] -and $x.Text -match '[\p{L}\p{N}]' -and [int][char]$x.Text[0] -lt 0xE000 -and -not $achados.Contains($x.Text)) { [void]$achados.Add($x.Text) }
                elseif ($x -is [string] -and $x -and -not $achados.Contains($x)) { [void]$achados.Add($x) }
                if ($x -is [Windows.DependencyObject]) { foreach ($c in @([Windows.LogicalTreeHelper]::GetChildren($x))) { $pilha.Enqueue($c) } }
            }
            (@($achados | Where-Object { [string]$_ -match '[\p{L}\p{N}]' }) | Select-Object -First 2) -join ' / '
        }
        $win.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler]{
            param($s, $e)
            $b = $e.OriginalSource
            $txt = & $script:textoDe $b
            if (-not $txt -and $b.Parent) { $txt = & $script:textoDe $b.Parent }
            if (-not $txt) { $txt = [string]$b.Name }
            $est = $(if ($b -is [Windows.Controls.Primitives.ToggleButton]) { $(if ($b.IsChecked) { ' -> ligado' } else { ' -> desligado' }) } else { '' })
            $script:tst.Cliques++; Log-Teste ('clicou: ' + $txt + $est)
        })
        $win.Add_Closed({
            $r = '{0} cliques, {1} ok, {2} com aviso/falha, {3} erros' -f $script:tst.Cliques, $script:tst.Ok, $script:tst.Falha, $script:tst.Erro
            Log-Teste ('fechou o Orbis · ' + $r)
            try { Add-Content (Join-Path $script:pastaTeste 'RESUMO.txt') ((Get-Date -Format 'dd/MM HH:mm') + '  ' + $r + '  (' + (Split-Path $script:arqTeste -Leaf) + ')') -Encoding UTF8 } catch { } try { Copy-Item (Join-Path $PastaKit 'relatorios\*.txt') $script:pastaTeste -Force -ErrorAction SilentlyContinue } catch { } })
        Log-Teste ('===== abriu o Orbis (versão de teste) · ' + (Get-Date -Format 'dd/MM/yyyy'))
    }    $win.Add_ContentRendered({
        Fundo-Area $script:area
        if ($inicioDireto) {
            # voltou de uma troca de tema: o icone "salta" e os blocos sobem em cascata
            $st = New-Object Windows.Media.ScaleTransform 0.4, 0.4, 24, 24
            $ui.imgIcone.RenderTransform = $st
            Animar $st $propSX 1 650 60 $mola; Animar $st $propSY 1 650 60 $mola
            Animar-Entrada $ui.pgInicio 65 40
            Mover-Pilula $ui.thArea $ui.trkArea (Ind-Area) 3 $false
            Mover-Pilula $ui.thModo $ui.trkModo $(if ($script:modoHub -eq 'AVANCADO') { 1 } else { 0 }) 2 $false
            if ($script:area -ne 'JOGOS') { Atualizar-Trabalho }
        } else {
            $sl = $ui.imgLogoP.RenderTransform; $sl.ScaleX = 0.5; $sl.ScaleY = 0.5
            Animar $sl $propSX 1 800 80 $mola; Animar $sl $propSY 1 800 80 $mola
            Animar-Entrada $ui.enEscolha 90 60
            Focar-Destino $script:area $false
            [void]$ui[$script:destinos[$script:area].B].Focus()
        }
        Atualizar; $timer.Start()
        if (-not $script:primeiraAbertura) { Aplicar-Perfil }
        # aquece a troca de tema quando a janela fica ociosa
        [void]$win.Dispatcher.BeginInvoke([Action]{ try { $m = Mapa-Tema $script:escuroAgora; Recolorir $ui.btTema; $script:cacheLogo = @{}; foreach ($q in 'app\logo\logo-escuro.png', 'app\logo\logo-claro.png') { $png = Join-Path $PastaKit $q; if (Test-Path $png) { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = [Uri]$png; $bi.EndInit(); $bi.Freeze(); $script:cacheLogo[$png] = $bi } }; Hex-Cor ([Windows.Media.Colors]::White) | Out-Null } catch { } }, [Windows.Threading.DispatcherPriority]::ApplicationIdle)
    })
    $win.Add_Closed({ $timer.Stop(); $poll.Stop(); $tarefaTimer.Stop() })
    [void]$win.ShowDialog()
    try { $bg.Stop(); $bg.Dispose() } catch { }
    }
} catch {
    $erro = $_.Exception.Message
    try { Add-Content -Path (Join-Path $PastaKit 'relatorios\log-otimizacao.txt') -Value ("Hub falhou: " + $erro) -Encoding UTF8 } catch { }
    Log-Teste ('ERRO DO APP: ' + $erro)
    Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PastaScripts 'menu.ps1')) | Out-Null
} finally {
    if ($temMutex) { try { $mutex.ReleaseMutex() } catch { } }
}
