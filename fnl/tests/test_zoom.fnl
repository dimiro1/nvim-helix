;; Verify that zooming a split preserves its view and surrounding layout.
(local test (require :mini.test))
(local child (test.new_child_neovim))
(local eq test.expect.equality)

(fn restart []
  "Start each case with enough room for a resized three-window layout."
  (child.restart ["-u" "init.lua"])
  (set child.o.lines 40)
  (set child.o.columns 120))

(local T (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))
(local api child.api)

(fn splits []
  "Focus the top right of three tiled windows and return its handle."
  (child.cmd "edit init.lua")
  (child.cmd "vsplit | split | vertical resize 30")
  (api.nvim_get_current_win))

(fn layout []
  "Snapshot the split tree and the size of every window in the active tab."
  (local wins (api.nvim_tabpage_list_wins 0))
  {:tree (child.fn.winlayout)
   :widths (vim.tbl_map api.nvim_win_get_width wins)
   :heights (vim.tbl_map api.nvim_win_get_height wins)})

(fn tabs []
  "Count all tabs, including the hidden zoom tab."
  (length (api.nvim_list_tabpages)))

(fn toggle []
  "Exercise the normal-mode zoom shortcut."
  (child.type_keys "<C-w>" "m"))

(fn zoomed? []
  "Read the zoom state for the child's current tab."
  (child.lua_func #((. (require :config.zoom) :is_zoom))))

(fn file [win]
  "Return the name displayed in a particular split."
  (vim.fs.basename (api.nvim_buf_get_name (api.nvim_win_get_buf win))))

(fn float [focus]
  "Open a small floating scratch window alongside the tiled layout."
  (api.nvim_open_win (api.nvim_create_buf false true) focus
                     {:relative :editor :row 1 :col 1 :width 10 :height 3}))

(fn save []
  "Trigger the workspace save hook with the current directory."
  (api.nvim_exec_autocmds :User {:pattern :WorkspaceSave :data {:root (child.fn.getcwd)}}))

(tset T "Ctrl-w m zooms the current window to the only one on screen"
  (fn []
    (splits)
    (toggle)
    (eq (tabs) 2)
    (eq (length (api.nvim_tabpage_list_wins 0)) 1)
    (eq (file 0) "init.lua")
    (eq (zoomed?) true)))

(tset T "the zoom tab stays hidden"
  (fn []
    (splits)
    (toggle)
    (eq child.o.showtabline 0)))

(tset T "Ctrl-w m again restores the exact layout and focus"
  (fn []
    (local origin (splits))
    (local before (layout))
    (toggle)
    (toggle)
    (eq (tabs) 1)
    (eq (layout) before)
    (eq (api.nvim_get_current_win) origin)))

(tset T "Space w m toggles zoom through the window menu"
  (fn []
    (splits)
    (child.type_keys "<Space>" "w" "m")
    (eq (tabs) 2)
    (child.type_keys "<Space>" "w" "m")
    (eq (tabs) 1)))

(tset T "unzoom carries the cursor back to the original window"
  (fn []
    (local origin (splits))
    (local buf (api.nvim_create_buf false true))
    (api.nvim_buf_set_lines buf 0 -1 false (vim.fn.repeat ["cursor target"] 30))
    (api.nvim_set_current_buf buf)
    (toggle)
    (api.nvim_win_set_cursor 0 [20 4])
    (toggle)
    (eq (api.nvim_win_get_cursor origin) [20 4])))

(tset T "unzoom carries a buffer switched to while zoomed"
  (fn []
    (local origin (splits))
    (toggle)
    (child.cmd "edit Makefile")
    (toggle)
    (eq (file origin) :Makefile)))

(tset T "unzoom leaves the other windows on their buffers"
  (fn []
    (local origin (splits))
    (fn others []
      "Read the buffers in the untouched splits, in layout order."
      (icollect [_ win (ipairs (api.nvim_tabpage_list_wins 0))]
        (when (not= win origin) (api.nvim_win_get_buf win))))
    (local before (others))
    (toggle)
    (child.cmd "edit Makefile")
    (toggle)
    (eq (others) before)))

(tset T "unzoom carries the focused window when the zoom was split"
  (fn []
    (local origin (splits))
    (toggle)
    (child.cmd "split | edit Makefile")
    (toggle)
    (eq (tabs) 1)
    (eq (file origin) :Makefile)))

(tset T ":Zoom toggles zoom like Ctrl-w m"
  (fn []
    (splits)
    (local before (layout))
    (child.cmd "Zoom")
    (eq (tabs) 2)
    (eq (zoomed?) true)
    (child.cmd "Zoom")
    (eq (tabs) 1)
    (eq (layout) before)))

(tset T ":Zoom takes no arguments"
  (fn []
    (eq (child.lua_func #(. (vim.api.nvim_get_commands {}) :Zoom :nargs)) "0")
    (eq (child.lua_func #(pcall (fn [] (vim.cmd "Zoom now")))) false)))

(tset T "a lone window does not zoom"
  (fn []
    (child.cmd "edit init.lua")
    (toggle)
    (eq (tabs) 1)
    (eq (zoomed?) false)))

(tset T "a lone window beside a float does not zoom"
  (fn []
    (child.cmd "edit init.lua")
    (float false)
    (toggle)
    (eq (tabs) 1)))

(tset T "a floating window does not zoom"
  (fn []
    (splits)
    (float true)
    (child.lua_func #((. (require :config.zoom) :toggle)))
    (eq (tabs) 1)))

(tset T "unzoom from a float inside the zoom closes it without carrying the float"
  (fn []
    (local origin (splits))
    (toggle)
    (float true)
    (child.lua_func #((. (require :config.zoom) :toggle)))
    (eq (tabs) 1)
    (eq (file origin) "init.lua")))

(tset T "unzoom survives the original window closing while zoomed"
  (fn []
    (local origin (splits))
    (toggle)
    (api.nvim_win_close origin true)
    (toggle)
    (eq (tabs) 1)
    (eq (length (api.nvim_tabpage_list_wins 0)) 2)))

(tset T "unzoom keeps the zoom as a plain tab once its layout tab is gone"
  (fn []
    (splits)
    (toggle)
    (child.cmd "tabonly")
    (toggle)
    (eq (tabs) 1)
    (eq (zoomed?) false)))

(tset T "a workspace save ends every zoom before the session is written"
  (fn []
    (local origin (splits))
    (local before (layout))
    (toggle)
    (save)
    (eq (tabs) 1)
    (eq (layout) before)
    (eq (api.nvim_get_current_win) origin)))

(tset T "saving a real workspace session stores the layout, not the zoom"
  (fn []
    (splits)
    (local before (layout))
    (toggle)
    (local session
      (child.lua_func
        (fn []
          (local wt (require :config.worktrees))
          (local root (vim.fn.tempname))
          (vim.fn.mkdir root :p)
          (wt.save_session root)
          (table.concat (vim.fn.readfile (wt.session_file root)) "\n"))))
    (eq (tabs) 1)
    (eq (layout) before)
    (eq (session:find "tabnew" 1 true) nil)))

(tset T "a workspace save also ends a zoom on a tab not in view"
  (fn []
    (splits)
    (toggle)
    (child.cmd "tabnew")
    (eq (tabs) 3)
    (save)
    (eq (tabs) 2)
    (eq (zoomed?) false)
    (eq (length (api.nvim_tabpage_list_wins 0)) 1)))

(tset T "repeating setup while zoomed preserves the view and one save hook"
  (fn []
    (splits)
    (local before (layout))
    (child.cmd "Zoom")
    (child.lua_func (fn [] (local zoom (require :config.zoom)) (zoom.setup) (zoom.setup)))
    (eq (zoomed?) true)
    (eq (length (api.nvim_get_autocmds {:group :config.zoom :event :User :pattern :WorkspaceSave})) 1)
    (api.nvim_exec_autocmds :User {:pattern :WorkspaceSave})
    (eq (tabs) 1)
    (eq (layout) before)))

(tset T "switching away while zoomed restores the split and latest file on return"
  (fn []
    (fn round-trip []
      "Leave a zoomed checkout, restore its layout and discard both temporary sessions."
      (local wt (require :config.worktrees))
      (local base (vim.fn.tempname))
      (local home (.. base "/home"))
      (local away (.. base "/away"))
      (vim.fn.mkdir home :p)
      (vim.fn.mkdir away :p)
      (each [_ name (ipairs ["left.txt" "right.txt" "latest.txt"])]
        (vim.fn.writefile [name "second line"] (.. home "/" name)))
      (vim.cmd.cd (vim.fn.fnameescape home))
      (vim.cmd "edit left.txt | vsplit right.txt")
      (vim.cmd.Zoom)
      (assert ((. (require :config.zoom) :is_zoom)))
      (vim.cmd.edit "latest.txt")
      (vim.api.nvim_win_set_cursor 0 [2 1])
      (assert (wt.switch away (fn [] nil)))
      (assert (wt.switch home))
      (wt.delete_session (wt.canonical home))
      (wt.delete_session (wt.canonical away)))
    (child.lua_func round-trip)
    (eq (tabs) 1)
    (eq (. (child.fn.winlayout) 1) :row)
    (eq (vim.tbl_map file (api.nvim_tabpage_list_wins 0)) ["left.txt" "latest.txt"])
    (eq (child.fn.expand "%:t") "latest.txt")
    (eq (child.fn.line ".") 2)
    (eq (zoomed?) false)))

(fn record-events []
  "Capture WindowZoom state and tab handles in the child across key presses."
  (child.lua_func
    (fn []
      (local events [])
      (set vim.g.zoom_events events)
      (vim.api.nvim_create_autocmd :User
        {:pattern :WindowZoom
         :callback (fn [ev]
                     (table.insert events {:zoomed ev.data.zoomed :tab ev.data.tab})
                     (set vim.g.zoom_events events))}))))

(tset T "zooming announces the zoom tab"
  (fn []
    (splits)
    (record-events)
    (toggle)
    (eq child.g.zoom_events [{:zoomed true :tab (api.nvim_get_current_tabpage)}])))

(tset T "unzooming announces the end of the zoom tab"
  (fn []
    (splits)
    (record-events)
    (toggle)
    (local tab (api.nvim_get_current_tabpage))
    (toggle)
    (eq child.g.zoom_events [{:zoomed true : tab} {:zoomed false : tab}])
    (eq (api.nvim_tabpage_is_valid tab) false)))

(tset T "a zoom kept as a plain tab is announced as ended"
  (fn []
    (splits)
    (record-events)
    (toggle)
    (child.cmd "tabonly")
    (toggle)
    (eq (. child.g.zoom_events 2) {:zoomed false :tab (api.nvim_get_current_tabpage)})))

(tset T "a workspace save announces each zoom it ends"
  (fn []
    (splits)
    (toggle)
    (local tab (api.nvim_get_current_tabpage))
    (child.cmd "tabnew")
    (record-events)
    (save)
    (eq child.g.zoom_events [{:zoomed false : tab}])))

(tset T "a refused zoom announces nothing"
  (fn []
    (child.cmd "edit init.lua")
    (record-events)
    (toggle)
    (eq (length child.g.zoom_events) 0)))

(tset T "Ctrl-w m is mapped with a description for the window infobox"
  (fn []
    (eq (child.lua_func #(. (vim.fn.maparg "<C-w>m" :n false true) :desc)) "Zoom window (toggle)")))

(tset T "Ctrl-w m shadows no native window command"
  (fn []
    (local tags (child.fn.getcompletion "CTRL-W_" :help))
    (eq (vim.tbl_contains tags :CTRL-W_o) true)
    (eq (vim.tbl_contains tags :CTRL-W_m) false)))

T
