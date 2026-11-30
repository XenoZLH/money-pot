using System;
using System.Runtime.InteropServices;
using Accessibility;

// The Windows Flutter release exposes its widget tree through MSAA.
public static class LedgerWindow
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string name, string title);

    [DllImport("oleacc.dll")]
    private static extern int AccessibleObjectFromWindow(IntPtr window, uint objectId,
        ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IAccessible root);

    public static bool Contains(IntPtr mainWindow, string text)
    {
        var view = FindWindowEx(mainWindow, IntPtr.Zero, "FLUTTERVIEW", null);
        if (view == IntPtr.Zero) return false;
        var iid = typeof(IAccessible).GUID;
        IAccessible root;
        if (AccessibleObjectFromWindow(view, 0xFFFFFFFC, ref iid, out root) != 0 || root == null)
            return false;
        return HasLabel(root, text);
    }

    private static bool HasLabel(IAccessible node, string text)
    {
        if ((node.get_accName(0) ?? "").Contains(text)) return true;
        for (int i = 1; i <= node.accChildCount; i++)
        {
            var child = node.get_accChild(i) as IAccessible;
            if (child != null && HasLabel(child, text)) return true;
            if (child == null && (node.get_accName(i) ?? "").Contains(text)) return true;
        }
        return false;
    }
}
