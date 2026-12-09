// Orbis - Copyright (C) 2026 Regauer - licença GPL-3.0 (veja LICENSE)
// Lancador do Orbis (antigo Otimizador Gamer).
// Abre o hub (scripts\hub.ps1) como administrador SEM nenhuma janela
// preta de CMD/PowerShell. Compilado com o csc.exe do proprio Windows.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

static class Lancador
{
    [STAThread]
    static void Main()
    {
        string pasta = AppDomain.CurrentDomain.BaseDirectory;
        string hub = Path.Combine(pasta, "scripts", "hub.ps1");
        if (!File.Exists(hub))
        {
            MessageBox.Show("Nao encontrei a pasta \"scripts\" do Orbis.\n\nProcurei em: " + hub,
                            "Orbis", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }
        string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        var info = new ProcessStartInfo(ps,
            "-NoProfile -ExecutionPolicy Bypass -STA -File \"" + hub + "\"");
        info.UseShellExecute = false;   // necessario para CreateNoWindow
        info.CreateNoWindow = true;     // sem janela de console
        info.WorkingDirectory = pasta;
        try { Process.Start(info); }
        catch (Exception e)
        {
            MessageBox.Show("Nao consegui abrir o Orbis:\n" + e.Message, "Orbis",
                            MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
