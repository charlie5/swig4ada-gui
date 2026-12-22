with
     GNAT.OS_Lib,

     ada.Characters.handling,
     ada.Directories,
     ada.IO_Exceptions,
     ada.Strings.fixed;


package body swig4ada_GUI.Filenames
is
   use ada.Strings.unbounded;

   package Sorting is new Vectors.generic_Sorting;


   procedure add (Name : in String;   To : in out Vector)
   is
   begin
      if not To.contains (Name)
      then
         To.append (Name);
      end if;
   end add;



   function absolute (Filename : in String;   Folder : in String := "") return String
   is
   begin
      return GNAT.OS_Lib.normalize_Pathname (Filename, Folder, resolve_Links => False);
   end absolute;



   function is_Within (Filename : in String;   Folder : in String) return Boolean
   is
   begin
      return         Filename'Length > Folder'Length + 1
            and then Filename (Filename'First .. Filename'First + Folder'Length) = Folder & '/';
   end is_Within;



   function from_Home (Filename : in String;   Home : in String) return String
   is
      Folder : constant String := (if Home'Length > 1 and then Home (Home'Last) = '/' then Home (Home'First .. Home'Last - 1)
                                                                                      else Home);
   begin
      if        Folder = ""     -- As every name is within it, by 'is_Within'.
        or else not is_Within (Filename, Folder)
      then
         return Filename;
      end if;

      return "~" & Filename (Filename'First + Folder'Length .. Filename'Last);
   end from_Home;



   function is_Readable (Filename : in String) return Boolean
   is
   begin
      return         GNAT.OS_Lib.is_regular_File         (Filename)
            and then GNAT.OS_Lib.is_read_accessible_File (Filename);
   end is_Readable;



   function system_Folders return Vector
   is
   begin
      return ["/usr/include", "/usr/local/include"];
   end system_Folders;



   C_Library_Headers : constant Vector :=     -- Those of the C library in a folder of the system itself: of the standards of C and of POSIX, and GNU's.
     ["aio.h",         "alloca.h",      "argp.h",        "argz.h",        "assert.h",      "byteswap.h",    "complex.h",     "cpio.h",
      "crypt.h",       "ctype.h",       "dirent.h",      "dlfcn.h",       "elf.h",         "endian.h",      "envz.h",        "err.h",
      "errno.h",       "error.h",       "execinfo.h",    "fcntl.h",       "features.h",    "fenv.h",        "float.h",       "fmtmsg.h",
      "fnmatch.h",     "fstab.h",       "fts.h",         "ftw.h",         "getopt.h",      "glob.h",        "grp.h",         "iconv.h",
      "inttypes.h",    "iso646.h",      "langinfo.h",    "libgen.h",      "libintl.h",     "limits.h",      "link.h",        "locale.h",
      "malloc.h",      "math.h",        "memory.h",      "monetary.h",    "mqueue.h",      "ndbm.h",        "netdb.h",       "nl_types.h",
      "obstack.h",     "paths.h",       "poll.h",        "printf.h",      "pthread.h",     "pty.h",         "pwd.h",         "regex.h",
      "resolv.h",      "sched.h",       "search.h",      "semaphore.h",   "setjmp.h",      "shadow.h",      "signal.h",      "spawn.h",
      "stdalign.h",    "stdarg.h",      "stdatomic.h",   "stdbit.h",      "stdbool.h",     "stdckdint.h",   "stddef.h",      "stdint.h",
      "stdio.h",       "stdlib.h",      "stdnoreturn.h", "string.h",      "strings.h",     "syslog.h",      "tar.h",         "termios.h",
      "tgmath.h",      "threads.h",     "time.h",        "uchar.h",       "ucontext.h",    "ulimit.h",      "unistd.h",      "utime.h",
      "utmp.h",        "utmpx.h",       "values.h",      "wchar.h",       "wctype.h",      "wordexp.h"];


   function named_Alike (Filename : in String;   Includer : in String) return Boolean
   is
      use ada.Characters.handling,
          ada.Directories;

      Name  : constant String  := to_Lower (simple_Name (Filename));
      Other : constant String  := to_Lower (simple_Name (Includer));
      Alike :          Natural := 0;
   begin
      if        not system_Folders.contains (containing_Directory (Filename))
        or else not system_Folders.contains (containing_Directory (Includer))
        or else C_Library_Headers.contains (Name)
      then
         return False;
      end if;

      while         Alike < Name'Length
        and then Alike < Other'Length
        and then Name (Name'First + Alike) = Other (Other'First + Alike)
      loop
         Alike := Alike + 1;
      end loop;

      return Alike >= 4;

   exception
      when ada.IO_Exceptions.Name_Error =>
         return False;     -- As where a name has no folder.
   end named_Alike;



   function likely_Root (Filename : in String) return String
   is
      Include : constant String  := "/include/";
      Found   : constant Natural := ada.Strings.fixed.Index (Filename, Include, Going => ada.Strings.Backward);
   begin
      if Found = 0
      then   return ada.Directories.containing_Directory (Filename);
      else   return Filename (Filename'First .. Found + Include'Length - 2);
      end if;
   end likely_Root;



   function tree_Root (Filename : in String) return String
   is
      Systems : constant Vector := system_Folders;     -- Named, as a loop over a function's result loses its elements.
   begin
      for System of Systems
      loop
         if is_Within (Filename, Folder => System)
         then
            declare
               Rest  : constant String  := Filename (Filename'First + System'Length + 1 .. Filename'Last);
               Slash : constant Natural := ada.Strings.fixed.Index (Rest, "/");
            begin
               return (if Slash = 0 then ""     -- As a header of the system's own folder is of no tree.
                                    else System & '/' & Rest (Rest'First .. Slash - 1));
            end;
         end if;
      end loop;

      return likely_Root (Filename);
   end tree_Root;



   function folder_Within (Name : in String;   Includer : in String;
                                               the_Tree : in out Tree) return String
   is
      use ada.Directories;

      most_Folders : constant := 10_000;
      most_Depth   : constant := 12;     -- As a link to a folder above would else be followed for ever.


      procedure list (Folder : in String;   Depth : in Positive := 1)
      is
         the_Search : Search_Type;
         the_Entry  : Directory_Entry_Type;
         Inner      : Filenames.Vector;
      begin
         the_Tree.Folders.append (Folder);
         start_Search (the_Search, Folder, "", [Directory => True, others => False]);

         while more_Entries (the_Search)
         loop
            get_next_Entry (the_Search, the_Entry);

            declare
               the_Name : constant String := simple_Name (the_Entry);
            begin
               if the_Name /= "." and then the_Name /= ".."
               then
                  Inner.append (Folder & "/" & the_Name);
               end if;
            end;
         end loop;

         end_Search (the_Search);
         Sorting.sort (Inner);

         for Each of Inner
         loop
            exit when Natural (the_Tree.Folders.Length) > most_Folders or else Depth = most_Depth;
            list (Each, Depth + 1);
         end loop;

      exception
         when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
            null;
      end list;


      function Shared (Folder : in String;   Other : in String) return Natural
      --
      -- The length of what the names of the two folders begin with alike, of whole folders.
      --
      is
         Least  : constant Natural := Natural'Min (Folder'Length, Other'Length);
         Result :          Natural := 0;
      begin
         for Each in 0 .. Least - 1
         loop
            exit when Folder (Folder'First + Each) /= Other (Other'First + Each);

            if Folder (Folder'First + Each) = '/'
            then
               Result := Each;
            end if;
         end loop;

         if         Folder (Folder'First .. Folder'First + Least - 1) = Other (Other'First .. Other'First + Least - 1)
           and then (        Folder'Length = Other'Length
                     or else (if Folder'Length > Least then Folder (Folder'First + Least) else Other (Other'First + Least)) = '/')
         then
            Result := Least;
         end if;

         return Result;
      end Shared;


      the_Root : constant String := tree_Root (Includer);
      Here     : constant String := containing_Directory (Includer);
      Best     :          unbounded_String;
      Nearest  :          Integer := -1;
      is_Tied  :          Boolean := False;
   begin
      if        the_Root = ""
        or else Name = ""
        or else Name (Name'First) = '/'
        or else ada.Strings.fixed.Index (Name, "..") /= 0
      then
         return "";
      end if;

      if the_Root /= the_Tree.Root
      then
         the_Tree.Root := to_unbounded_String (the_Root);
         the_Tree.Folders.clear;
         list (the_Root);
      end if;

      if Natural (the_Tree.Folders.Length) > most_Folders
      then
         return "";
      end if;

      for Each of the_Tree.Folders
      loop
         if is_Readable (absolute (Name, Folder => Each))
         then
            declare
               Near : constant Natural := Shared (Each, Here);
            begin
               if Near > Nearest
               then
                  Best    := to_unbounded_String (Each);
                  Nearest := Near;
                  is_Tied := False;

               elsif Near = Nearest
               then
                  is_Tied := True;
               end if;
            end;
         end if;
      end loop;

      return (if is_Tied then "" else to_String (Best));
   end folder_Within;


end swig4ada_GUI.Filenames;
