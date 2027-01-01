with
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Exports,
     swig4ada_GUI.Generator,
     swig4ada_GUI.Header,
     swig4ada_GUI.pkg_Config,
     swig4ada_GUI.text_File,

     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.Vectors,
     ada.Directories,
     ada.IO_Exceptions,
     ada.Strings.equal_case_insensitive,
     ada.Strings.fixed,
     ada.Strings.maps;


package body swig4ada_GUI.Draft
is
   use
        swig4ada_GUI.Filenames,

        ada.Characters.latin_1,
        ada.Strings.unbounded;



   function shown_Root (Filename : in String;   the_Header : in Header.item) return String
   --
   -- The folder which a header is included from, as shown by what the header itself includes.
   -- That is the nearest above it which has the likes of "foo/bar.h", or "" when it includes
   -- none such. But not one of the system's, which has the headers of many libraries, unless
   -- the header is within the first folder of the name there, as /usr/include/foo/bar.h is of
   -- <foo/baz.h>: TensorFlow's tensorflow/core/platform/profile_utils/
   -- android_armv7a_cpu_utils_helper.h includes <sys/types.h> first, which made /usr/include
   -- its root, so that the draft followed the system's absl, and gave it '-I/usr/include'
   -- ahead of '-I/usr/include/tensorflow', which swig4ada took, and gcc ignored, as it is its
   -- own, so that the wrapper used the system's absl::lts_20260817 where gcc read TensorFlow's
   -- absl::lts_20260526. Nor one which begins with './', which shows but the header's own
   -- folder: Eigen's src/BVH/KdBVH.h includes but "./InternalHeaderCheck.h", which made its
   -- own folder its root, so that the macro of its '#error' (EIGEN_BVH_MODULE_H, of Eigen's
   -- BVH) was looked for there alone (find_Umbrellas), and its draft stopped at it.
   --
   is
      use ada.Directories;


      function nearest_Above (Folder : in String;   Name : in String) return String
      is
      begin
         if is_Readable (Folder & '/' & Name)
         then
            return Folder;

         elsif Folder = "/"
         then
            return "";
         end if;

         return nearest_Above (containing_Directory (Folder), Name);
      end nearest_Above;

   begin
      for Each of the_Header.Includes
      loop
         declare
            Name : constant String := to_String (Each.Name);
         begin
            if         ada.Strings.fixed.Index (Name, "/")  > 1
              and then ada.Strings.fixed.Index (Name, "..") = 0
              and then Name (Name'First .. Name'First + 1) /= "./"
            then
               declare
                  Folder : constant String := nearest_Above (containing_Directory (Filename), Name);
                  First  : constant String := Name (Name'First .. ada.Strings.fixed.Index (Name, "/") - 1);
               begin
                  if         Folder /= ""
                    and then (        not Filenames.system_Folders.contains (Folder)
                              or else Filenames.is_Within (Filename, Folder => Folder & '/' & First))
                  then
                     return Folder;
                  end if;
               end;
            end if;
         end;
      end loop;

      return "";
   end shown_Root;



   function likely_Root (Filename : in String) return String
                         renames Filenames.likely_Root;



   function beside_Root (Filename : in String) return String
   --
   -- The folder which a header that shows none (shown_Root) is likely included from: that
   -- which the most of the headers beside it show, where it is below likely_Root, as their
   -- users' compiler is given it by '-I': gimp's gimpcolorprofileview.h includes nothing, and
   -- gimpwidgetstypes.h, beside it, includes <libgimpconfig/gimpconfigtypes.h>, of
   -- /usr/include/gimp-3.0, as /usr/include has no libgimpconfig. Else likely_Root, as where
   -- most of them show it, or a folder above it, by an include of the system's (TensorFlow's
   -- copy of curl's include/curl/*.h include <sys/types.h>). Not the header's own folder,
   -- which tells nothing more, as Eigen's src/BVH/KdBVH.h includes "./InternalHeaderCheck.h",
   -- and would narrow the folders above it which are looked in, as for the macro of an '#error'
   -- (find_Umbrellas). The headers beside it are those of its extension, as oneDNN's
   -- src/common has but '.hpp' files, of which deconvolution_pd.hpp includes but
   -- "oneapi/dnnl/dnnl.h" with a folder, which the system's /usr/include has, so that it was
   -- taken to be included from there, and the draft followed the system's oneDNN, of another
   -- version, as its own; else, where none of them shows one, the '.h' files, as upb's
   -- base/status.hpp is the only '.hpp' of its folder.
   --
   is
      use ada.Directories;

      package Count_Maps is new ada.Containers.indefinite_ordered_Maps (String, Positive);

      Likely : constant String := likely_Root (Filename);
      Folder : constant String := containing_Directory (Filename);

      Counts : Count_Maps.Map;
      Best   : unbounded_String := to_unbounded_String (Likely);
      Most   : Natural          := 0;


      procedure count (Pattern : in String)
      is
         the_Search : Search_Type;
         the_Entry  : Directory_Entry_Type;
      begin
         start_Search (the_Search, Folder, Pattern, [Ordinary_File => True, others => False]);

         while more_Entries (the_Search)
         loop
            get_next_Entry (the_Search, the_Entry);

            declare
               Beside : constant String := Folder & "/" & simple_Name (the_Entry);
            begin
               if Beside /= Filename
               then
                  declare
                     Root : constant String := shown_Root (Beside, Header.to_Header (text_File.load (Beside)));
                  begin
                     if Root not in "" | Folder
                     then
                        if Counts.contains (Root)
                        then   Counts.replace (Root, Counts (Root) + 1);
                        else   Counts.insert  (Root, 1);
                        end if;
                     end if;
                  end;
               end if;
            end;
         end loop;

         end_Search (the_Search);
      end count;

   begin
      if Folder = Likely
      then
         return Likely;
      end if;

      if Extension (Filename) not in "" | "h"
      then
         count ("*." & Extension (Filename));
      end if;

      if Counts.is_Empty
      then
         count ("*.h");
      end if;

      for Each in Counts.iterate     -- In the order of their names, so the first of as many is taken.
      loop
         if Count_Maps.Element (Each) > Most
         then
            Best := to_unbounded_String (Count_Maps.Key (Each));
            Most := Count_Maps.Element (Each);
         end if;
      end loop;

      if is_Within (to_String (Best), Folder => Likely)
      then   return to_String (Best);
      else   return Likely;
      end if;

   exception
      when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
         return Likely;
   end beside_Root;



   function to_Identifier (Name : in String) return String
   --
   -- The name of a header or folder, as an Ada identifier.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Name
      loop
         if Each in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9'
         then
            append (Result, Each);

         elsif Each = '+'
         then
            append (Result, 'p');     -- So 'foo++' is told from 'foo'.

         elsif         Length  (Result) > 0
              and then Element (Result, Length (Result)) /= '_'
         then
            append (Result, '_');
         end if;
      end loop;

      Result := trim (Result, ada.Strings.maps.null_Set, ada.Strings.maps.to_Set ('_'));

      if Result = ""
      then
         return "library";

      elsif Element (Result, 1) in '0' .. '9'
      then
         return "lib_" & to_String (Result);
      end if;

      return to_String (Result);
   end to_Identifier;



   function words_Of (Text : in String) return Header.Name_Set
   --
   -- Each word of the Text, outside comments, but numbers.
   --
   is
      Plain  : constant String := Header.without_Comments (Text);
      First  : Natural         := 0;
      Result : Header.Name_Set;
   begin
      for Each in Plain'Range
      loop
         if Plain (Each) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_'
         then
            if First = 0
            then
               First := Each;
            end if;

         elsif First /= 0
         then
            if Plain (First) not in '0' .. '9'
            then
               Result.include (Plain (First .. Each - 1));
            end if;

            First := 0;
         end if;
      end loop;

      return Result;
   end words_Of;



   function Files_of (Libraries : in String) return Filenames.Vector
   --
   -- Those of the Libraries, written as for the linker, which it finds, each by its full
   -- name, as one file may have several, as gcc's 'lib/../lib' or a link, as libpng.so is
   -- to libpng16.so.
   --
   is
      Words   : constant Filenames.Vector := Compiler.Words_of (Libraries);
      Folders : Filenames.Vector;
      Result  : Filenames.Vector;
   begin
      for Each of Words
      loop
         if Each'Length > 2 and then Each (Each'First .. Each'First + 1) = "-L"
         then
            Folders.append (Each (Each'First + 2 .. Each'Last));
         end if;
      end loop;

      for Each of Words
      loop
         if Each'Length > 2 and then Each (Each'First .. Each'First + 1) = "-l"
         then
            declare
               File : constant String := Compiler.library_File (Each (Each'First + 2 .. Each'Last), Folders);
            begin
               if File /= ""
               then
                  Filenames.add (ada.Directories.full_Name (File), To => Result);
               end if;
            end;
         end if;
      end loop;

      return Result;
   end Files_of;



   function Numbers (Text : in String) return Filenames.Vector
   --
   -- Those which the Text has, each once, as 'KF6' and 'qt6' have '6'.
   --
   is
      Result : Filenames.Vector;
      First  : Natural := 0;
   begin
      for Each in Text'Range
      loop
         if Text (Each) in '0' .. '9'
         then
            if First = 0
            then
               First := Each;
            end if;

            if        Each = Text'Last
              or else Text (Each + 1) not in '0' .. '9'
            then
               Filenames.add (Text (First .. Each), To => Result);
               First := 0;
            end if;
         end if;
      end loop;

      return Result;
   end Numbers;



   function number_Fit (Library : in String;   of_Headers : in Filenames.Vector) return Integer
   --
   -- How many of the numbers of the name of the Library, less any '.so' and what follows it,
   -- are among those of the names of the headers (of_Headers), less those which are not, as a
   -- later version of a library exports the same names: libKF6SonnetUi has the '6' of
   -- KF6/SonnetUi/sonnet/configview.h, and libKF5SonnetUi a '5' which it has not.
   --
   is
      Name   : constant String  := ada.Directories.simple_Name (Library);
      So     : constant Natural := ada.Strings.fixed.Index (Name, ".so");
      Last   : constant Natural := (if So = 0 then Name'Last else So - 1);
      Result :          Integer := 0;
   begin
      for Each of Numbers (Name (Name'First .. Last))
      loop
         Result := Result + (if of_Headers.contains (Each) then 1 else -1);
      end loop;

      return Result;
   end number_Fit;



   function drafted (Headers     : in     Filenames.Vector;
                     Modules     : in     Module.Vector;
                     Named       : in     String;
                     only_Chosen : in     Boolean;
                     gcc_Ahead   : in     Header.Definition_Map;
                     Defined     :    out Header.Definition_Map;
                     Wanted      :    out Header.Definition_Map) return Item
   --
   -- The draft of to_Draft (below). The gcc_Ahead are macros which it defines ahead of the headers
   -- as gcc defines them, which a draft before this one found, and they count as such where the
   -- condition of an include is weighed (Values_of, and the names of an '#ifdef' or '#ifndef').
   -- The Defined are those which this one so defines, without parameters, and the Wanted are,
   -- of those, the ones which would have made an include likely that it passed over as
   -- doubtful, with those which their bodies name.
   --
   is
      package Header_Maps is new ada.Containers.indefinite_ordered_Maps (String, Header.item, "=" => Header."=");
      package Given_Maps  is new ada.Containers.indefinite_ordered_Maps (String, Header.Definition_Map, "=" => Header.Definition_Maps."=");
      package Sure_Maps   is new ada.Containers.indefinite_ordered_Maps (String, Filenames.Vector,      "=" => Filenames.Vectors."=");
      package Scope_Maps  is new ada.Containers.indefinite_ordered_Maps (String, String);

      package Sorting     is new Filenames.Vectors.generic_Sorting;

      the_Headers : Header_Maps.Map;     -- Those of the library which have been read, by their absolute names.


      function asks_Home (Filename : in String;   Ahead : in Header.Known_Macros) return Boolean
      --
      -- Whether the reading of the header of the Filename may turn on its folder
      -- (Header.asks_Home), so that it is given it (Header.at_Home), as where it is not yet read.
      -- Each call of at_Home is so guarded, as to copy the Ahead for each header read made boost
      -- geometry's drafts take 20% longer, where an if-expression passes the Ahead as they are.
      --
      is (not the_Headers.contains (Filename) or else Header.asks_Home (the_Headers (Filename), Ahead));


      package Undone_Maps is new ada.Containers.indefinite_ordered_Maps (String, Header.Name_Set, "=" => Header.Name_Sets."=");

      Undone    : Undone_Maps.Map;     -- Of each header which leaves macros to an include which undefines them, those (load),
      Undoings  : Undone_Maps.Map;     -- and of each file which such an include comes to, the macros which it undefines.
      Left_out  : Undone_Maps.Map;     -- Of each header, its includes which but undefine macros, which the draft does not follow (visit),
      Includers : Undone_Maps.Map;     -- and of each which it follows, the headers which include it.

      All_Chosen  : Filenames.Vector;
      Chosen      : Filenames.Vector;     -- Less any which the modules bind.
      Roots       : Filenames.Vector;     -- Of the chosen,
      Found_Roots : Filenames.Vector;     -- and the folders of the library which have what the ordered include, though a compiler would not find it (find_Folders).

      Outer       : Filenames.Vector;     -- The Added, and the chosen ones which no other includes, before them.
      Added       : Filenames.Vector;     -- Those whose types the chosen use without including them, which are included ahead of them (find_Missing).
      Ordered     : Filenames.Vector;     -- All, each after those whose types it uses.
      Bound       : Filenames.Vector;     -- Those which the binding is to be of.
      Doubtful    : Filenames.Vector;     -- Those which are included only on some condition.
      Given       : Given_Maps.Map;       -- Of each which is ordered, the macros which the header that includes it gives it (visit),
      Scoped      : Scope_Maps.Map;       -- and the namespaces which it includes it within, where they are any (Header.Include.Scope).
      Sure_In     : Sure_Maps.Map;        -- Of each macro which one that is ordered defines surely (Header.sure_Macros), those which do.
      pkg_Folders : Filenames.Vector;     -- Of pkg-config's packages, those of headers which the ordered include (find_Folders),
                                          -- and the folders of the library's tree which have those which neither gcc nor pkg-config finds (folder_Within).
      Stop_Places : Filenames.Vector;     -- Those of the library's tree, or of pkg-config's packages, which have what gcc stopped at as it was asked of the names which it does not know (find_Missing).

      the_Tree : Filenames.Tree;     -- That which folder_Within looked in last.


      function Root_of (Filename : in String;   of_Chosen : in Boolean := False) return String
      --
      -- The longest of the roots which has the header, or of those of the chosen.
      --
      is
         Result : unbounded_String;


         procedure consider (Root : in String)
         is
         begin
            if         is_Within (Filename, Folder => Root)
              and then Root'Length > Length (Result)
            then
               Result := to_unbounded_String (Root);
            end if;
         end consider;

      begin
         for Each of Roots
         loop
            consider (Each);
         end loop;

         if not of_Chosen
         then
            for Each of Found_Roots
            loop
               consider (Each);
            end loop;
         end if;

         if Result = ""
         then   return ada.Directories.containing_Directory (Filename);
         else   return to_String (Result);
         end if;
      end Root_of;


      function short_Name (Filename : in String) return String
      --
      -- The name as from the root.
      --
      is
      begin
         return Filename (Filename'First + Root_of (Filename)'Length + 1 .. Filename'Last);
      end short_Name;


      function Subfolder (Filename : in String) return String
      --
      -- The folder of the root which has the header, or "" when it is in the root itself.
      --
      is
         Name  : constant String  := short_Name (Filename);
         Slash : constant Natural := ada.Strings.fixed.Index (Name, "/");
      begin
         return (if Slash = 0 then "" else Name (Name'First .. Slash - 1));
      end Subfolder;


      function included_Name (Filename : in String) return String
      --
      -- As it is written in an include, such as "foo.h" or <foo/bar.h>.
      --
      is
         Name : constant String := short_Name (Filename);
      begin
         if (for some Each of system_Folders => is_Within (Filename, Folder => Each))
         then   return '<' & Name & '>';
         else   return '"' & Name & '"';
         end if;
      end included_Name;


      function found_Header (the_Include : in Header.Include;   Includer : in String) return String
      --
      -- The absolute name of what is included, or "" when it is not of the library.
      --
      is
         Name : constant String := to_String (the_Include.Name);


         function is_of_Library (Filename : in String) return Boolean
         --
         -- One in a folder of the system may well be of another library, unless it is quoted. Not
         -- the Includer itself, by brackets, as syslog-ng's compat/glib.h includes <glib.h>, which
         -- is GLib's, and the draft took for an include of itself, so that pkg-config was not
         -- asked of it, and gcc, asked of the names which it does not know (find_Missing), stopped
         -- at it, and the folder of the library's tree which has it (folder_Within), compat, was
         -- given, whose string.h hid the C library's from the wrapper.
         --
         is
         begin
            if         not the_Include.is_Quoted
              and then Filename = Includer     -- Each of which is an absolute name, as found_Header gives it, or as the chosen are made.
            then
               return False;
            end if;

            if (for some Each of Modules =>        Each.Bound.contains (Filename)
                                           or else (         Each.Known.contains (Filename)
                                                    and then not Chosen.contains (Filename)))
            then
               return False;     -- It is known by the import of the module.
            end if;

            return        Chosen.contains (Filename)
                  or else (         is_Readable (Filename)
                           and then (        the_Include.is_Quoted
                                     or else not system_Folders.contains (Root_of (Filename))
                                     or else (         Subfolder (Includer) /= ""
                                              and then Subfolder (Includer) = Subfolder (Filename))
                                     or else named_Alike (Filename, Includer => Includer)));
         end is_of_Library;


         function gcc_Finds_Other (Beside : in String) return Boolean
         --
         -- Whether gcc or g++ finds another file than that Beside the Includer for the Name, in a
         -- folder of its own, as it looks beside the Includer only for a quoted include: spa's
         -- utils/defs.h includes <string.h>, which is the C library's, and the draft took spa's
         -- utils/string.h beside it, which uses the macros of defs.h, so that it placed that ahead
         -- of defs.h, and swig4ada stopped at its SPA_PRINTF_FUNC (3, 0); but glibc's string.h
         -- includes <bits/libc-header-start.h>, which is the one beside it.
         --
         is
         begin
            for is_CPP in Boolean
            loop
               for Each of Compiler.search_Folders (is_CPP)
               loop
                  declare
                     Found : constant String := absolute (Name, Folder => Each);
                  begin
                     if is_Readable (Found)
                     then
                        return Found /= Beside;     -- The first which it finds.
                     end if;
                  end;
               end loop;
            end loop;

            return False;
         end gcc_Finds_Other;


         Beside : constant String := absolute (Name, Folder => ada.Directories.containing_Directory (Includer));
      begin
         if Name = ""     -- A computed include, whose header is not known (visit).
         then
            return "";

         elsif         is_of_Library (Beside)
           and then (the_Include.is_Quoted or else not gcc_Finds_Other (Beside))
         then
            return Beside;
         end if;

         for Each of Roots
         loop
            declare
               Below : constant String := absolute (Name, Folder => Each);
            begin
               if is_of_Library (Below)
               then
                  return Below;
               end if;
            end;
         end loop;

         for Each of Found_Roots
         loop
            declare
               Below : constant String := absolute (Name, Folder => Each);
            begin
               if is_of_Library (Below)
               then
                  return Below;
               end if;
            end;
         end loop;

         return "";
      end found_Header;


      function undoes (File : in String;   Macro : in String) return Boolean
      --
      -- Whether the File undefines the Macro, by an '#undef' in any part, after which it does not
      -- define it again, as m1.h does where it gives its includes another definition.
      --
      is
      begin
         if File = ""
         then
            return False;
         end if;

         if not Undoings.contains (File)
         then
            declare
               use ada.Strings.fixed;

               Text  : constant String := text_File.load (File);
               Names : Header.Name_Set;
               First : Positive := Text'First;
               Last  : Natural;


               function skipped (From : in Positive;   Upto : in Natural) return Positive
               --
               -- The first of the Text from From which is no blank, else past Upto.
               --
               is
                  Cursor : Positive := From;
               begin
                  while Cursor <= Upto and then Text (Cursor) in ' ' | ASCII.HT
                  loop
                     Cursor := Cursor + 1;
                  end loop;

                  return Cursor;
               end skipped;

            begin
               while First <= Text'Last
               loop
                  Last := Index (Text, [1 => ASCII.LF], From => First);
                  Last := (if Last = 0 then Text'Last else Last - 1);

                  declare
                     Cursor : Positive := skipped (First, Last);
                  begin
                     if Cursor <= Last and then Text (Cursor) = '#'
                     then
                        Cursor := skipped (Cursor + 1, Last);

                        if         Cursor + 6 <= Last
                          and then Text (Cursor .. Cursor + 4) in "undef" | "defin"
                          and then (       Text (Cursor .. Cursor + 5) = "undef "
                                   or else Text (Cursor .. Cursor + 5) = "undef" & ASCII.HT
                                   or else (         Cursor + 6 <= Last
                                            and then Text (Cursor .. Cursor + 5) = "define"
                                            and then Text (Cursor + 6) in ' ' | ASCII.HT))
                        then
                           declare
                              is_Undef   : constant Boolean  := Text (Cursor) = 'u';
                              Name_First : constant Positive := skipped (Cursor + (if is_Undef then 5 else 6), Last);
                              Name_Last  :          Natural  := Name_First - 1;
                           begin
                              while Name_Last < Last and then Header.is_Word (Text (Name_Last + 1))
                              loop
                                 Name_Last := Name_Last + 1;
                              end loop;

                              if Name_Last < Name_First
                              then
                                 null;

                              elsif is_Undef
                              then
                                 Names.include (Text (Name_First .. Name_Last));

                              else
                                 Names.exclude (Text (Name_First .. Name_Last));
                              end if;
                           end;
                        end if;
                     end if;
                  end;

                  First := Last + 2;
               end loop;

               Undoings.insert (File, Names);
            end;
         end if;

         return Undoings (File).contains (Macro);
      end undoes;


      procedure note (Name : in String;   Under : in String;   Within : in out Undone_Maps.Map)
      --
      -- Adds the Name to those of the key Under.
      --
      is
      begin
         if not Within.contains (Under)
         then
            Within.insert (Under, Header.Name_Sets.empty_Set);
         end if;

         Within (Under).include (Name);
      end note;


      procedure load (Filename : in String)
      --
      -- A macro which the header defines ahead of an include, which a compiler reads, and leaves
      -- to it to undefine is not sure of it, as swig4ada follows no include: clang's TypeBase.h
      -- defines IMAGE_TYPE ahead of each include of its X-macro file OpenCLImageTypes.def, which
      -- undefines it, so that swig4ada read the file under its last definition, which is within
      -- the body of a function, where the draft places it after TypeBase.h, and that file had too
      -- the GENERIC_IMAGE_TYPE of Specifiers.h, which includes it within an enumeration. The
      -- draft undefines such a macro after the header (Undone).
      --
      is
      begin
         if not the_Headers.contains (Filename)
         then
            declare
               the_Header : Header.Item := Header.to_Header (text_File.load (Filename));
               Undoing    : Header.Name_Set;
            begin
               for Each in the_Header.handed_Macros.iterate
               loop
                  declare
                     Macro : constant String := Header.Place_Maps.Key (Each);
                  begin
                     if (for some Include in Header.Place_Maps.Element (Each) .. the_Header.Includes.last_Index
                         => not the_Header.Includes (Include).is_Doubtful
                            and then undoes (found_Header (the_Header.Includes (Include), Filename), Macro))
                     then
                        Undoing.include (Macro);
                     end if;
                  end;
               end loop;

               declare
                  -- A definition which the header gives its includes is not given to those after
                  -- one whose file undefines it, as a compiler then has it undefined, though the
                  -- draft does not follow that, as one within a declaration: LLVM's Metadata.h
                  -- defines HANDLE_METADATA_LEAF as 'CLASS##Kind,' ahead of its include of
                  -- Metadata.def within 'enum MetadataKind {', which undefines it at its end, and
                  -- then HANDLE_METADATA as 'class CLASS;' ahead of another, at which Metadata.def
                  -- defines HANDLE_METADATA_LEAF by that, and the draft gave it both, so that
                  -- swig4ada read 'MDStringKind,' where a declaration may be. The file of each
                  -- include is found once (file_of).
                  --
                  Last  : constant Natural := the_Header.Includes.last_Index;
                  Files : array (1 .. Last) of unbounded_String;
                  Found : array (1 .. Last) of Boolean := [others => False];


                  function file_of (Include : in Positive) return String
                  is
                  begin
                     if not Found (Include)
                     then
                        Files (Include) := to_unbounded_String (found_Header (the_Header.Includes (Include), Filename));
                        Found (Include) := True;
                     end if;

                     return to_String (Files (Include));
                  end file_of;

               begin
                  for Each in the_Header.given_Definitions.iterate
                  loop
                     declare
                        Macro : constant String := Header.given_Definition_Maps.Key (Each);
                     begin
                        for Definition of the_Header.given_Definitions (Each)
                        loop
                           for Include in Definition.First .. Definition.Last - 1
                           loop
                              if         not the_Header.Includes (Include).is_Doubtful
                                and then undoes (file_of (Include), Macro)
                              then
                                 Definition.Last := Include;
                                 exit;
                              end if;
                           end loop;
                        end loop;
                     end;
                  end loop;
               end;

               if not Undoing.is_Empty
               then
                  the_Header.sure_Macros.difference (Undoing);

                  for Each of Undoing
                  loop
                     the_Header.sure_Values.exclude (Each);
                     the_Header.sure_Hiding.exclude (Each);
                  end loop;

                  Undone.insert (Filename, Undoing);
               end if;

               the_Headers.insert (Filename, the_Header);
            end;
         end if;
      end load;


      Visited   : Filenames.Vector;     -- Those which 'visit' has begun on,
      Revisited : Filenames.Vector;     -- and those which it has begun on again, with the macros which an include gives them.


      -- An include which 'visit' passed over as doubtful: of the Includer, its Found header, and the
      -- macros which the Includer was Given.
      --
      type Passing is
         record
            Includer : unbounded_String;
            Found    : unbounded_String;
            Include  : Header.Include;
            Given    : Header.Definition_Map;
         end record;

      package Passing_Vectors is new ada.Containers.Vectors (Positive, Passing);

      Passed_over    : Passing_Vectors.Vector;
      Defined_So_Far : Header.Definition_Map;     -- The macros which the draft defines ahead of the headers as gcc defines them (note_Defined).


      procedure note_Defined (Name : in String;   Definition : in String)
      --
      -- Keeps a macro which the draft defines ahead of the headers as gcc defines it, by its
      -- Definition, its name and body, as a value which the condition of an include may test
      -- (Wanted); not one of parameters, whose value no condition takes.
      --
      is
      begin
         if         Definition'Length > Name'Length
           and then Definition (Definition'First + Name'Length) = '('
         then
            return;
         end if;

         Defined_So_Far.include (Name, Definition);
      end note_Defined;


      function is_Unseen (Macro : in String) return Boolean;     -- Ahead of its body, which needs what is declared after these.


      function is_Defined (Macro : in String;   Includer : in String;
                                                Plainly  : in Boolean := False) return Boolean
      --
      -- Whether a header which has been ordered defines the Macro, outside any part which is
      -- doubtful, as floatfann.h does FANN_INCLUDE. One which is doubtful does not count, else
      -- a header which defines the macro that it is included on would count itself in, as
      -- fixedfann.h does with FIXEDFANN. Nor does one which is still being visited, which may
      -- define it after its include of the Includer, nor the Includer itself, whose defines
      -- before the include have been counted already (Header.Include.is_Doubtful), and whose
      -- defines after it do not count: FL/math.h defines that on which it includes the math.h
      -- of the system after it does so. Nor does one which a macro hides that another header
      -- which has been ordered defines (Header.hiding_Names, one deep): mbedtls's ctr_drbg.h
      -- defines MBEDTLS_CTR_DRBG_USE_PSA_CRYPTO only where MBEDTLS_AES_C is not, which its
      -- configuration defines. A macro which hides is but one defined Plainly (Header.is_Plain),
      -- as a header may be left out for it, where one which makes an include likely may be
      -- defined in a part which the condition of is taken as likely for a '!' ahead of more:
      -- boost's config/lambda.hpp defines BOOST_MPL_CFG_NO_FULL_LAMBDA_SUPPORT within '#if
      -- !defined (BOOST_MPL_CFG_NO_FULL_LAMBDA_SUPPORT) && (defined (...) || ...)', which
      -- gcc does not see, and the include of full_lambda.hpp which it would hide, gcc follows.
      -- Nor where swig4ada, as it reads the headers ordered, does not have it (is_Unseen).
      --
      is
      begin
         return         Sure_In.contains (Macro)
                and then (for some Each of Sure_In (Macro) =>          Each /= Includer
                                                              and then (not Plainly or else Header.is_Plain (the_Headers (Each), Macro))
                                                              and then not (for some Name of Header.hiding_Names (the_Headers (Each), Macro)
                                                                              =>         Sure_In.contains (Name)
                                                                                 and then (for some Other of Sure_In (Name) =>          Other /= Each
                                                                                                                              and then Header.is_Plain (the_Headers (Other), Name))))
                and then not is_Unseen (Macro);
      end is_Defined;


      -- Of each macro which the compiler's C++ library decides, as swig4ada reads a header
      -- where it defines the macros of the library's headers which that includes (Header.
      -- Known_Macros.Library, read_Library), its definition there, "" where it undefines it, or
      -- "?" where it may or may not be defined; and of each header, the macros which it so
      -- decides.
      --
      package decided_Maps is new ada.Containers.indefinite_ordered_Maps (String, Header.Name_Set, "=" => Header.Name_Sets."=");

      Library_Values : Header.Definition_Map;
      Decided_In     : decided_Maps.Map;


      function is_Decided (Name : in String) return Boolean
      --
      -- Whether the library decides that the macro of the Name is defined, as a definition of it.
      --
      is (         Library_Values.contains (Name)
          and then Library_Values (Name) not in "" | "?");


      procedure decide (Values : in out Header.Definition_Map;   By : in String)
      --
      -- Puts in place of each of the Values which the header By decides by the library what it
      -- decides, or takes it out where it is not sure to be defined.
      --
      is
         Names : Header.Name_Set;
      begin
         if not Decided_In.contains (By)
         then
            return;
         end if;

         for Each in Values.iterate
         loop
            if Decided_In (By).contains (Header.Definition_Maps.Key (Each))
            then
               Names.insert (Header.Definition_Maps.Key (Each));
            end if;
         end loop;

         for Each of Names
         loop
            if is_Decided (Each)
            then   Values.include (Each, Library_Values (Each));
            else   Values.exclude (Each);
            end if;
         end loop;
      end decide;


      function is_CPP return Boolean;     -- Whether the draft is of C++, as the headers ordered so far tell (below),
      function so_Far_CPP return Boolean;     -- and the headers visited so far, or its modules.


      function Values_of (Condition : in String;   Includer : in String;
                                                   Given    : in Header.Definition_Map;
                                                   Plainly  : in Boolean := False) return Header.Definition_Map
      --
      -- The macros which the Condition of the Includer's include names, as those Given to the
      -- Includer are defined, or those which the draft defines ahead of the headers (gcc_Ahead),
      -- or as a header which has been ordered defines them surely (is_Defined), the latest
      -- (Header.Item.sure_Values), with the macros which their bodies name; but only where the
      -- latest is Plainly so (Header.is_Plain), where asked.
      --
      is
         Values : Header.Definition_Map := gcc_Ahead;     -- As the draft defines them ahead of the headers, under those Given.


         procedure add (Name : in String;   Depth : in Natural)
         is
         begin
            if        Values.contains (Name)
              or else Depth > 9
            then
               return;

            elsif Library_Values.contains (Name)     -- As swig4ada reads the header which defines it, with the macros of the C++ library.
            then
               if is_Decided (Name)
               then
                  declare
                     Definition : constant String := Library_Values (Name);
                  begin
                     Values.insert (Name, Definition);

                     for Other of Header.Names_of (Definition (Definition'First + Name'Length .. Definition'Last))
                     loop
                        add (Other, Depth + 1);
                     end loop;
                  end;
               end if;

               return;

            elsif not is_Defined (Name, Includer => Includer,  Plainly => Plainly)
            then
               return;
            end if;

            for Each of reverse Sure_In (Name)     -- The latest, as an earlier definition does not hold after it.
            loop
               if Each /= Includer
               then
                  if         the_Headers (Each).sure_Values.contains (Name)     -- Not where it defines it with parameters, or again where it may not.
                    and then (not Plainly or else Header.is_Plain (the_Headers (Each), Name))
                  then
                     declare
                        Definition : constant String := the_Headers (Each).sure_Values (Name);
                     begin
                        Values.insert (Name, Definition);

                        for Other of Header.Names_of (Definition (Definition'First + Name'Length .. Definition'Last))
                        loop
                           add (Other, Depth + 1);
                        end loop;
                     end;
                  end if;

                  return;
               end if;
            end loop;
         end add;

      begin
         for Each in Given.iterate
         loop
            Values.include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
         end loop;

         for Each of Header.Names_of (Condition)
         loop
            add (Each, Depth => 0);
         end loop;

         return Values;
      end Values_of;


      No_Asking : constant Header.Known_Macros := (others => <>);

      function asked_For (Includer : in String) return Header.Known_Macros;     -- Ahead of its body, which needs what is declared after these.


      function is_Likely (the_Include : in Header.Include;   Includer : in String;
                                                           Given    : in Header.Definition_Map) return Boolean
      --
      -- Whether the Includer's include is likely by the value of macros (Header.is_Likely), as
      -- Values_of has them. boost's auto_rec.hpp includes limits/auto_rec_256.hpp within '#if
      -- BOOST_PP_LIMIT_MAG == 256', which its config/limits.hpp defines as 256, and each of its
      -- headers of limits is included so, without which swig4ada did not expand its macros whole
      -- (BOOST_MPL_AUX_NA_SPEC), and stopped at what was left of them. An include within a part
      -- for C++ alone is likely where the draft is of C++, as the headers visited so far, which
      -- come to it ahead of those which they include, or its modules tell (so_Far_CPP): Qt's
      -- qglobal.h includes qflags.h and the like within '#if defined(__cplusplus)'.
      --
      is
      begin
         return         the_Include.value_Condition /= ""
                and then Header.is_Likely (the_Include, Values_of (to_String (the_Include.value_Condition), Includer, Given),
                                           is_CPP   => is_CPP or else so_Far_CPP,
                                           Asking   => (if Index (the_Include.value_Condition, "__has_") /= 0 then asked_For (Includer) else No_Asking),
                                           Includer => Includer);
      end is_Likely;


      function is_Unread (the_Include : in Header.Include;   Includer : in String;
                                                           Given    : in Header.Definition_Map) return Boolean
      --
      -- Whether no reader sees the Includer's include, as it is within a part after others of
      -- its '#if' whose condition fails by the value of macros (Header.is_Unseen), as Values_of
      -- has them: boost parser's tuple.hpp includes boost/hana.hpp in the '#else' of '#if
      -- BOOST_PARSER_USE_STD_TUPLE', which its config.hpp defines as 1, and as the part is taken
      -- for one which swig4ada sees, the draft followed it, which g++ does not. But only by a
      -- macro which is Plainly defined, as for one which hides (is_Defined), as a part which is
      -- taken for one that swig4ada sees for a '!' ahead of more may define it: asio's
      -- detail/config.hpp defines BOOST_ASIO_HAS_IO_URING_AS_DEFAULT within '#if
      -- !defined(BOOST_ASIO_HAS_EPOLL) && defined(BOOST_ASIO_HAS_IO_URING)', which gcc does not
      -- see, and its impl/scheduler.ipp includes reactor.hpp in the '#else' of an '#if' of it.
      --
      is
      begin
         return         the_Include.prior_Condition /= ""
                and then Header.is_Unseen (the_Include, Values_of (to_String (the_Include.prior_Condition), Includer, Given,  Plainly => True),
                                           is_CPP   => is_CPP or else so_Far_CPP,
                                           Asking   => (if Index (the_Include.prior_Condition, "__has_") /= 0 then asked_For (Includer) else No_Asking),
                                           Includer => Includer);
      end is_Unread;


      function is_Made (the_Include : in Header.Include;   Includer : in String) return Boolean
      --
      -- Whether the Includer's include is made where swig4ada and a compiler read the headers,
      -- as the draft follows it (visit): not within a declaration, nor doubtful, but for one on
      -- whether a macro is defined which a header that has been ordered defines surely, so that
      -- gcc is asked of it where it is not followed, and its folders are found: cogl-types.h
      -- includes <glib-object.h> within '#ifdef COGL_HAS_GTYPE_SUPPORT', which cogl-defines.h
      -- defines, and its 'cogl_handle_get_type (void) G_GNUC_CONST;' stopped swig4ada.
      --
      is
      begin
         if        the_Include.in_Declaration
           or else the_Include.Name = ""     -- A computed include, whose header is not known (visit).
         then
            return False;

         elsif not the_Include.is_Doubtful
         then
            return True;
         end if;

         declare
            Needed : constant Header.Name_Set := Header.needed_Names (the_Include);
         begin
            return         (for some Name of Needed => is_Defined (Name, Includer => Includer) or else gcc_Ahead.contains (Name))
                   or else is_Likely (the_Include, Includer, Given => Header.Definition_Maps.empty_Map);
         end;
      end is_Made;


      has_Library   : Boolean := False;       -- Whether make_library_Ahead has made the
      Library_Base  : Header.Known_Macros;    -- macros which swig4ada defines ahead of the headers of a draft of C++, with those of the C++ library,
      visited_Names : Header.Name_Set;        -- and those which the headers visited define, in any part (visit).


      function options_Ahead (CPP : in Boolean) return Header.Known_Macros
      --
      -- The macros which swig4ada defines ahead of a header of a draft, of C++ where CPP, where it
      -- is given '-compiler-macros', with the Library, of those of the C++ library, in C++
      -- (Header.Known_Macros), under the standard of a module, else that which gcc compiles with
      -- of itself, as the draft is likely to be given (choose_Standard), which is chosen only
      -- once the headers are ordered; with the '-D', '-U' and '-I' of the modules' options, and
      -- among the Names those which the modules define, whole. None where swig4ada knows not the
      -- option, whose Library is then null.
      --
      is
         Given    : unbounded_String;
         Standard : unbounded_String;
      begin
         if Compiler.swig_compiler_Macros (is_CPP => CPP).is_Empty
         then
            return (others => <>);
         end if;

         for Each of Modules
         loop
            for Word of Each.Options
            loop
               if         Word'Length > 2
                 and then Word (Word'First .. Word'First + 1) in "-D" | "-U" | "-I"
               then
                  append (Given, Generator.to_Option (Word) & ' ');

               elsif      Word'Length > 5
                 and then Word (Word'First .. Word'First + 4) = "-std="
               then
                  Standard := to_unbounded_String (Word);
               end if;
            end loop;
         end loop;

         if Standard = ""
         then
            for Each of Module.Standards_of (is_CPP => CPP)
            loop
               if Each.Version <= Compiler.own_Version (is_CPP => CPP)
               then
                  Standard := to_unbounded_String (Module.Option_of (Each, is_CPP => CPP));
               end if;
            end loop;
         end if;

         return Result : Header.Known_Macros := Module.option_Macros ((if CPP then "-c++ " else "") & Compiler.compiler_Options (is_CPP => CPP) & ' ' & to_String (Given) & to_String (Standard))
         do
            for Each of Modules
            loop
               Result.Names.union (Header.defined_Names (text_File.load (to_String (Each.Filename))));

               for Filename of Each.Bound
               loop
                  Result.Names.union (Header.defined_Names (text_File.load (Filename)));
               end loop;
            end loop;
         end return;
      end options_Ahead;


      procedure make_library_Ahead
      --
      -- Makes the Library_Base, once: the macros which swig4ada defines ahead of a header of a
      -- draft of C++, as options_Ahead has them. It is made in place, as a copy of it for each
      -- header visited made drafting take 1% longer.
      --
      is
      begin
         if not has_Library
         then
            has_Library  := True;
            Library_Base := options_Ahead (CPP => True);
         end if;
      end make_library_Ahead;


      has_C_Base    : Boolean := False;       -- Whether seen_Base has made the
      C_Base        : Header.Known_Macros;    -- macros which swig4ada defines ahead of the headers of a draft of C, as Library_Base has those of one of C++.

      package Number_Vectors is new ada.Containers.Vectors (Positive, Positive);
      package defining_Maps  is new ada.Containers.indefinite_ordered_Maps (String, Number_Vectors.Vector, "=" => Number_Vectors."=");

      Defining_At : defining_Maps.Map;     -- Of each macro which the headers ordered define or undefine, in any part, the numbers of those which do in Ordered, the latest last (visit).


      procedure note_Defining (Macro : in String;   Number : in Positive)
      --
      -- Notes that the header ordered at the Number defines or undefines the Macro (Defining_At).
      --
      is
      begin
         if not Defining_At.contains (Macro)
         then
            Defining_At.insert (Macro, Number_Vectors.empty_Vector);
         end if;

         if        Defining_At (Macro).is_Empty
           or else Defining_At (Macro).last_Element /= Number     -- As where it both defines and undefines it.
         then
            Defining_At (Macro).append (Number);
         end if;
      end note_Defining;


      type seen_End is
         record
            Values : Header.Definition_Map;     -- As a Header.Reading has them,
            Unsure : Header.Name_Set;
            CPP    : Boolean;                   -- in a draft of C++ where so.
         end record;

      package seen_End_Maps is new ada.Containers.indefinite_ordered_Maps (String, seen_End);

      seen_Ends : seen_End_Maps.Map;     -- Of each header ordered which seen_End_of has read, by its name.


      type unseen_Answer is
         record
            Count  : Natural;     -- How many headers ordered defined or undefined the macro,
            CPP    : Boolean;     -- in a draft of C++ where so,
            Unseen : Boolean;     -- and is_Unseen's answer then.
         end record;

      package unseen_Maps is new ada.Containers.indefinite_ordered_Maps (String, unseen_Answer);

      Unseen_Of : unseen_Maps.Map;     -- Of each macro which is_Unseen has weighed.


      function seen_Base (CPP : in Boolean) return Header.Known_Macros
      --
      -- The macros which swig4ada defines ahead of a header of a draft, of C++ where CPP, as
      -- options_Ahead has them, made once.
      --
      is
      begin
         if CPP
         then
            make_library_Ahead;
            return Library_Base;
         end if;

         if not has_C_Base
         then
            has_C_Base := True;
            C_Base     := options_Ahead (CPP => False);
         end if;

         return C_Base;
      end seen_Base;


      procedure take (Known : in out Header.Known_Macros;   Name : in String;   Value : in String)
      --
      -- Makes the macro of the Name one of the Known as the Value has it: its definition ('X 1'),
      -- else "" where it is not defined, or "?" where it may or may not be (seen_Value).
      --
      is
      begin
         if Value = "?"
         then
            Known.Predefined.exclude (Name);
            Known.Names     .include (Name);

         elsif Value = ""
         then
            Known.Predefined.exclude (Name);
            Known.Names     .exclude (Name);

         else
            Known.Predefined.include (Name, Value);
            Known.Names     .include (Name);
         end if;
      end take;


      function seen_End_of (Number : in Positive;   Depth : in Natural;
                                                    Base  : in Header.Known_Macros;
                                                    CPP   : in Boolean) return seen_End;

      function seen_Value (Name  : in String;   Upto : in Natural;
                                                Depth : in Natural;
                                                Base  : in Header.Known_Macros;
                                                CPP   : in Boolean;
                                                Own   : in Header.Name_Set) return String
      --
      -- What swig4ada has of the macro of the Name after the first Upto headers ordered, as it
      -- reads them, those which the draft follows: its definition ('X 1'), "" where it is not
      -- defined, or "?" where it may or may not be. Of the latest of them which defines or
      -- undefines it, in any part, what it has at its end (seen_End_of), but where it leaves it as
      -- it was, as in a part which swig4ada does not see; else as the Base defines it, else "?"
      -- where it may be defined ahead, as a header visited defines it, but the Own, else "".
      --
      is
      begin
         if Defining_At.contains (Name)
         then
            for Number of reverse Defining_At (Name)
            loop
               if Number <= Upto
               then
                  if Depth > 16     -- As each header is read once a draft, this need not be more.
                  then
                     return "?";
                  end if;

                  declare
                     the_End : constant seen_End := seen_End_of (Number, Depth + 1, Base, CPP);
                  begin
                     if the_End.Unsure.contains (Name)
                     then
                        return "?";

                     elsif the_End.Values.contains (Name)
                     then
                        return the_End.Values (Name);
                     end if;
                  end;
               end if;
            end loop;
         end if;

         return (if    Base.Predefined.contains (Name)                          then Base.Predefined (Name)
                 elsif        not Base.is_Whole
                       or else Base.Names.contains (Name)
                       or else (         visited_Names.contains (Name)
                                and then not Own.contains (Name))               then "?"
                 else                                                                "");
      end seen_Value;


      function seen_End_of (Number : in Positive;   Depth : in Natural;
                                                    Base  : in Header.Known_Macros;
                                                    CPP   : in Boolean) return seen_End
      --
      -- The macros which swig4ada is sure of at the end of the header ordered at the Number, and
      -- those which it is not, as it reads it (Header.Reading_of), in a draft of C++ where CPP,
      -- with the Base, those which may be defined ahead, as the headers visited define them, but
      -- its own, and of each which it tests, as the header which includes it gives it (Given),
      -- else as the draft defines it ahead (gcc_Ahead), else as the headers ordered ahead of it
      -- have it (seen_Value), whole: one which nothing defines is not defined. It is read once a
      -- draft, and again where the draft is found to be of C++.
      --
      is
         Filename : constant String := Ordered (Number);
      begin
         if        not seen_Ends.contains (Filename)
           or else seen_Ends (Filename).CPP /= CPP
         then
            declare
               Known : Header.Known_Macros := Base;
            begin
               Known.Names.union      (visited_Names);
               Known.Names.difference (the_Headers (Filename).Macros);     -- As its own guard is not defined ahead of it.

               for Name of the_Headers (Filename).tested_Names
               loop
                  take (Known, Name, (if    Given (Filename).contains (Name) then Given (Filename) (Name)
                                      elsif gcc_Ahead.contains (Name)        then gcc_Ahead (Name)
                                      else                                        seen_Value (Name, Number - 1, Depth, Base, CPP, Own => the_Headers (Filename).Macros)));
               end loop;

               declare
                  the_Reading : constant Header.Reading := Header.Reading_of (text_File.load (Filename), is_CPP       => CPP,
                                                                                                         Ahead        => (if asks_Home (Filename, Known) then Header.at_Home (Known, Filename) else Known),
                                                                                                         Doubtful_Too => False);
               begin
                  seen_Ends.include (Filename, (Values => the_Reading.Values,
                                                Unsure => the_Reading.Unsure,
                                                CPP    => CPP));
               end;
            end;
         end if;

         return seen_Ends (Filename);
      end seen_End_of;


      function is_Seen (the_Include : in Header.Include;   Includer : in String;
                                                         Given    : in Header.Definition_Map) return Boolean
      --
      -- Whether swig4ada is sure to take the value_Condition of the Includer's include for true,
      -- where it names a macro which a header ordered defines or undefines in a part which is not
      -- sure (Header.Item.Macros), but which the macros that the draft is to be given and the
      -- values of the headers ordered so far decide, as swig4ada reads them (seen_Value), whole,
      -- as one which nothing defines is not defined: boost's config/compiler/gcc.hpp defines
      -- BOOST_HAS_FLOAT128 within '#if defined(_GLIBCXX_USE_FLOAT128) &&
      -- !defined(__STRICT_ANSI__)', which swig4ada defines from the start since 47c0f533, as g++
      -- does under GNU's standards, math/tools/config.hpp BOOST_MATH_USE_FLOAT128 where that is
      -- defined, and cstdfloat_types.hpp BOOST_CSTDFLOAT_HAS_INTERNAL_FLOAT128_T where that is,
      -- and cstdfloat_cmath.hpp includes math/tools/nothrow.hpp, which defines
      -- BOOST_MATH_NOTHROW, within '#if defined(BOOST_CSTDFLOAT_HAS_INTERNAL_FLOAT128_T) &&
      -- defined(BOOST_MATH_USE_FLOAT128) && !defined(BOOST_CSTDFLOAT_NO_LIBQUADMATH_SUPPORT)',
      -- so that swig4ada stopped at its 'quadmath_snprintf (...) BOOST_MATH_NOTHROW;'. Not where
      -- the condition asks by an operator, as '__has_include', nor where the Base is not whole,
      -- as of an older swig4ada, as a name which nothing defines may then be defined. An include
      -- which is doubtful but for whether a macro is defined, which has no value_Condition, is
      -- weighed so by its needed_Names, any of which will do ('defined (A) || defined (B)'):
      -- grpc's support/port_platform.h defines GPR_GCC_ATOMIC for Linux, and undefines it within
      -- '#if defined(GPR_GCC_ATOMIC) && !defined(__ATOMIC_RELAXED)', which swig4ada defines
      -- since 4944ce8d, and its atm.h includes atm_gcc_atomic.h within '#if
      -- defined(GPR_GCC_ATOMIC)', which the draft passed over, so that swig4ada knew not its
      -- gpr_atm.
      --
      is
         function needed_Condition return String
         is
            Result : unbounded_String;
         begin
            for Name of Header.needed_Names (the_Include)
            loop
               append (Result, (if Result = "" then "" else " || ") & "defined (" & Name & ")");
            end loop;

            return to_String (Result);
         end needed_Condition;

         Condition : constant String := (if the_Include.value_Condition /= "" then to_String (the_Include.value_Condition)
                                                                              else needed_Condition);
      begin
         if        Condition = ""
           or else ada.Strings.fixed.Index (Condition, "__has_") /= 0
         then
            return False;
         end if;

         declare
            Names : constant Header.Name_Set := Header.Names_of (Condition);
         begin
            if not (for some Name of Names =>          Defining_At.contains (Name)
                                              and then not Given    .contains (Name)
                                              and then not gcc_Ahead.contains (Name)
                                              and then not is_Defined (Name, Includer => Includer))     -- As else is_Likely has weighed it.
            then
               return False;
            end if;

            declare
               CPP   : constant Boolean             := is_CPP or else so_Far_CPP;
               Base  : constant Header.Known_Macros := seen_Base (CPP);
               Known :          Header.Known_Macros := Base;
            begin
               if not Base.is_Whole
               then
                  return False;
               end if;

               Known.Names.union (visited_Names);

               for Name of Names
               loop
                  take (Known, Name, (if    Given.contains (Name)     then Given (Name)
                                      elsif gcc_Ahead.contains (Name) then gcc_Ahead (Name)
                                      else                                 seen_Value (Name, Ordered.last_Index, Depth => 0, Base => Base, CPP => CPP, Own => Header.Name_Sets.empty_Set)));
               end loop;

               return Header.doubtful_Parts ("#if " & Condition & LF & "x" & LF & "#endif" & LF, CPP, Known) (2).Part = 0;     -- Where the 'x' is sure to be seen.
            end;
         end;
      end is_Seen;


      function is_Unseen (Macro : in String) return Boolean
      --
      -- Whether swig4ada does not have the Macro after the headers ordered, as it reads them with
      -- the macros which the draft is to be given (seen_Value), whole, though a header ordered
      -- defines it where to_Header is sure of it, as in a part which it sees where no macro is
      -- defined but its own (Header.is_Bare): boost's config/stdlib/libstdcpp3.hpp defines
      -- BOOST_NO_CXX11_HDR_FUNCTIONAL within '#if (BOOST_LIBSTDCXX_VERSION < 40300) ||
      -- !defined(BOOST_LIBSTDCXX11)', which holds where none is, and which swig4ada, given
      -- '-compiler-macros' and '-std=c++20', does not see, as it defines __GNUC__, by which the
      -- header defines its version, and __cplusplus, by which it defines BOOST_LIBSTDCXX11; and
      -- boost parameter's aux_/tagged_argument.hpp includes boost/function.hpp within '#if
      -- defined(BOOST_NO_CXX11_HDR_FUNCTIONAL)', and else <functional>, so that, once swig4ada
      -- 47c0f533 defined __GLIBCXX__, by which boost's select_stdlib_config.hpp chooses
      -- libstdcpp3.hpp, the draft followed boost.function's headers, which g++ does not read, and
      -- the wrapper named their 'boost::core'. Not where a header which is still being visited
      -- may define it, as those come to the Includer by the macros which they give it, which
      -- the callers weigh apart; nor where the Base is not whole, as of an older swig4ada. The
      -- answer is kept while no header ordered since defines or undefines the macro (Unseen_Of),
      -- as is_Made and Values_of ask it of each include, and to work it out each time made
      -- boost's drafts take half as long again.
      --
      is
      begin
         if not Defining_At.contains (Macro)     -- As no header ordered then defines it, and nothing is sure of it.
         then
            return False;
         end if;

         declare
            CPP   : constant Boolean := is_CPP or else so_Far_CPP;
            Count : constant Natural := Natural (Defining_At (Macro).Length);
         begin
            if         Unseen_Of.contains (Macro)
              and then Unseen_Of (Macro).Count = Count
              and then Unseen_Of (Macro).CPP   = CPP
            then
               return Unseen_Of (Macro).Unseen;
            end if;

            declare
               Base   : constant Header.Known_Macros := seen_Base (CPP);
               Unseen : constant Boolean             :=         Base.is_Whole
                                                        and then seen_Value (Macro, Ordered.last_Index, Depth => 0, Base => Base, CPP => CPP, Own => Header.Name_Sets.to_Set (Macro)) = "";
            begin
               Unseen_Of.include (Macro, (Count, CPP, Unseen));
               return Unseen;
            end;
         end;
      end is_Unseen;


      type library_Decision is (none, not_Seen, sure_Seen);     -- Of an include which swig4ada does not see only with the macros of the C++ library, or is sure to see only with them.

      package Decision_Vectors is new ada.Containers.Vectors (Positive, library_Decision);


      procedure visit (Filename : in String;   Includer  : in String                := "";
                                               Include   : in Natural               := 0;
                                               Inherited : in Header.Definition_Map := Header.Definition_Maps.empty_Map)
      --
      -- Adds the header and those which it includes to 'Ordered'. One which is included only on
      -- some condition is not, unless it is chosen, or it is but whether a macro is defined and
      -- a header visited defines it: fann.h has its declarations, and includes the others, only
      -- where FANN_INCLUDE is defined, and else includes floatfann.h, which defines it and then
      -- includes fann.h again; or swig4ada is sure to take it for true by the values which the
      -- headers visited define (is_Likely), as boost's '# if BOOST_PP_LIMIT_MAG == 256'. Nor is
      -- one which it includes within the braces of a declaration, as LLVM's Attributes.inc is a
      -- part of 'enum AttrKind' of Attributes.h.
      --
      -- Of the macros which the Includer has defined ahead of the Include, by its number, it is
      -- given those which it tests (Header.given_Macros), as a compiler reads it with them: an
      -- include which they hide is not followed, and one on whether they are defined is. A header
      -- which is still being visited, which such an include comes to, is visited again with them,
      -- and so ordered there, as a compiler reads it there: libxml2's tree.h has all but its
      -- include of parser.h only where XML_TREE_INTERNALS is defined, which parser.h does around
      -- its include of tree.h, ahead of its own declarations, which use those of tree.h. So is a
      -- macro of parameters which the header uses in its code, as an X-macro, which declares
      -- what a compiler sees there. A header is not given those which it defines itself, ahead
      -- of an include of itself, as fltk's FL/math.h does its guard, as it is then the header
      -- which includes itself that has its declarations.
      --
      -- So are those which the headers that include the Includer, and so on, have defined ahead
      -- of their includes, the nearest definition of each, which are Inherited, as a compiler
      -- reads it with them too, but those which it defines itself, as it may be visited again
      -- by an include of itself from another header: Eigen's InternalHeaderCheck.h is but an '#error' where EIGEN_CORE_MODULE_H, the
      -- guard of Eigen/Core, is not defined, and Eigen/Core includes Array.h, which includes it.
      --
      -- Of the Inherited, which have the Includer's own too, it is given those which it names
      -- but does not test, as X11's Intrinsic.h defines 'externalref' as 'extern' ahead of
      -- including Core.h, which uses it, though they are kept apart (Used), as they are only to be
      -- defined around the header (Defines), and do not decide what is seen of it, so are no
      -- cause to visit it again.
      --
      is
         Macros  : Header.Definition_Map;     -- Those given which it tests,
         Used    : Header.Definition_Map;     -- and those which it names, of which Defines takes those of its code.
         Decided : Decision_Vectors.Vector;   -- Of each of its includes, by its number, what the C++ library decides of it (read_Library).


         procedure read_Library
         --
         -- Where swig4ada reads the header with the macros of the C++ library (Library_Base), in a
         -- draft of C++, and it tests them, or one which the library decides (Library_Values), as
         -- boost parser's config.hpp tests '__cpp_lib_concepts', which <iterator> defines, and its
         -- detail/text/config.hpp the BOOST_PARSER_USE_CONCEPTS of that, or one of the library's
         -- own which swig4ada does not define from the start (since 47c0f533), as wxWidgets'
         -- math.h tests '_GLIBCXX_CMATH', the guard of <cmath>, it is read with them and
         -- without (Header.Reading_of), each with the macros given to it, the others which the
         -- library decides, but without, and those which the headers visited, but itself, may
         -- define, as may be defined ahead, but without those which swig4ada defines from the
         -- start, of the headers which every wrapper includes, as '__cpp_lib_concepts', as else a
         -- macro which the header decides by one of them is not one which the library decides: an
         -- include which swig4ada does not see only with them is not followed, as config.hpp's of
         -- subrange.hpp in the '#else' of '#if defined (__cpp_lib_ranges) &&
         -- BOOST_PARSER_USE_CONCEPTS', at which the draft placed config.hpp after the headers
         -- which it gives BOOST_PARSER_USE_CONCEPTS, and defined that as 0 around them, where
         -- swig4ada and g++ see 1; and one which it is sure to see only with them is, though it is
         -- doubtful. The macros which it is sure of at its end otherwise are those which the
         -- library decides, for the headers after it.
         --
         is
            use type Header.Library_Function;

            function is_Asked (Name : in String) return Boolean
            --
            -- Whether the library may decide a test of the Name: one of what it has, '__has_include',
            -- one which it decides, or one of its own, but one which swig4ada defines from the start
            -- ('_GLIBCXX_RELEASE'), which is in each reading, once the Library_Base is made.
            --
            is (        ada.Strings.fixed.Head (Name, 10) = "__cpp_lib_"
                or else Name                              = "__has_include"
                or else Library_Values.contains (Name)
                or else (         ada.Strings.fixed.Head (Name, 8) = "_GLIBCXX"
                         and then not (has_Library and then Library_Base.Predefined.contains (Name))));

         begin
            if not so_Far_CPP
            then
               return;
            end if;

            if not (for some Name of the_Headers (Filename).tested_Names => is_Asked (Name))
            then
               return;
            end if;

            make_library_Ahead;

            if        Library_Base.Library = null
              or else not (for some Name of the_Headers (Filename).tested_Names => is_Asked (Name))     -- As it is made now.
            then
               return;
            end if;

            declare
               Base : Header.Known_Macros renames Library_Base;
               Text : constant String := text_File.load (Filename);
            begin
               declare
                  Without : Header.Known_Macros := Base;
                  With_It : Header.Known_Macros;
               begin
                  Without.Library := null;
                  Without.Names.union      (visited_Names);
                  Without.Names.difference (the_Headers (Filename).Macros);

                  for Each in gcc_Ahead.iterate
                  loop
                     Without.Predefined.include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
                     Without.Names     .include (Header.Definition_Maps.Key (Each));
                  end loop;

                  for Each in Macros.iterate
                  loop
                     Without.Predefined.include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
                     Without.Names     .include (Header.Definition_Maps.Key (Each));
                  end loop;

                  With_It         := Without;
                  With_It.Library := Base.Library;

                  declare
                     Library : Header.Name_Set;     -- Those of the library which swig4ada defines from the start, which the reading
                  begin                             -- without the library has not, as '__cpp_lib_concepts', which boost parser's
                     for Each in Without.Predefined.iterate     -- config.hpp tests.
                     loop
                        if ada.Strings.fixed.Head (Header.Definition_Maps.Key (Each), 10) = "__cpp_lib_"
                        then
                           Library.include (Header.Definition_Maps.Key (Each));
                        end if;
                     end loop;

                     for Each of Library
                     loop
                        Without.Predefined.exclude (Each);
                        Without.Names     .exclude (Each);
                     end loop;
                  end;

                  for Each in Library_Values.iterate
                  loop
                     declare
                        Name : constant String := Header.Definition_Maps.Key (Each);
                     begin
                        if         is_Decided (Name)
                          and then not Macros.contains (Name)
                          and then not the_Headers (Filename).Macros.contains (Name)     -- As one which it defines itself is not decided ahead of it.
                        then
                           With_It.Predefined.include (Name, Header.Definition_Maps.Element (Each));
                           With_It.Names     .include (Name);
                        end if;
                     end;
                  end loop;

                  declare
                     Doubtful  : constant Boolean        := (for some Each of the_Headers (Filename).Includes => Each.is_Doubtful);     -- As only such may be sure_Seen.
                     With_Them : constant Header.Reading := Header.Reading_of (Text, is_CPP => True, Ahead => (if asks_Home (Filename, With_It) then Header.at_Home (With_It, Filename) else With_It), Doubtful_Too => Doubtful);
                     Otherwise : constant Header.Reading := Header.Reading_of (Text, is_CPP => True, Ahead => (if asks_Home (Filename, Without) then Header.at_Home (Without, Filename) else Without), Doubtful_Too => Doubtful);
                     Names     :          Header.Name_Set;


                     function Value (Of_It : in Header.Reading;   Ahead : in Header.Known_Macros;   Name : in String) return String
                     is (if    Of_It.Values.contains (Name)    then Of_It.Values (Name)
                         elsif Ahead.Predefined.contains (Name) then Ahead.Predefined (Name)     -- As one which it leaves as it was.
                         else                                       "?");

                  begin
                     for Each of the_Headers (Filename).Includes
                     loop
                        Decided.append ((if    Each.Line not in With_Them.Unseen'Range                                                 then none
                                         elsif With_Them.Unseen   (Each.Line).Part /= 0 and then Otherwise.Unseen   (Each.Line).Part  = 0 then not_Seen
                                         elsif With_Them.Doubtful (Each.Line).Part  = 0 and then Otherwise.Doubtful (Each.Line).Part /= 0 then sure_Seen
                                         else                                                                                              none));
                     end loop;

                     for Each in With_Them.Values.iterate
                     loop
                        Names.include (Header.Definition_Maps.Key (Each));
                     end loop;

                     for Each in Otherwise.Values.iterate
                     loop
                        Names.include (Header.Definition_Maps.Key (Each));
                     end loop;

                     for Name of Names
                     loop
                        if Value (With_Them, With_It, Name) /= Value (Otherwise, Without, Name)
                        then
                           Library_Values.include (Name, Value (With_Them, With_It, Name));

                           if not Decided_In.contains (Filename)
                           then
                              Decided_In.insert (Filename, Header.Name_Sets.empty_Set);
                           end if;

                           Decided_In (Filename).include (Name);
                        end if;
                     end loop;
                  end;
               end;
            end;
         end read_Library;


         function Decision_of (Number : in Positive) return library_Decision
         is (if Number <= Decided.last_Index then Decided (Number) else none);


         function computed_Name (Macro : in String) return String
         --
         -- The name which the Macro gives the header of a computed include ('"boost/config/
         -- compiler/gcc.hpp"', quoted or in brackets), where each definition of it which swig4ada
         -- may see in the headers visited gives the same, else "". Each which defines it in any
         -- part is read as swig4ada sees it (Header.as_Seen), with the macros which it defines of
         -- itself, by '-compiler-macros', which a draft is given where it knows it, else by
         -- '-platform-macros', and those which the headers visited define, in any part, as they
         -- may be defined ahead: boost's select_compiler_config.hpp defines BOOST_COMPILER_CONFIG
         -- in a part for each compiler, and swig4ada sees that of '#elif defined (__GNUC__)'.
         --
         -- Within brackets, a macro which the headers visited define is expanded, as a compiler
         -- expands the pieces of a computed include, though not those of a string: thrust's
         -- execution_policy.h defines '__THRUST_DEVICE_SYSTEM_EXECUTION_POLICY_HEADER' as
         -- '<__THRUST_DEVICE_SYSTEM_ROOT/execution_policy.h>', which its device_system.h defines
         -- as 'thrust/system/__THRUST_DEVICE_SYSTEM_NAMESPACE', and that as 'cuda' in the part
         -- which swig4ada sees, so the draft did not follow it, and the 'par_t' which
         -- thrust::device is of was unknown to swig4ada. Each such is expanded where each
         -- definition of it which swig4ada may see gives the same, else the name is "". A header
         -- which defines one is read so without its own macros among those which may be defined
         -- ahead of it, as else its '#ifndef' of a default, as device_system.h's of
         -- THRUST_DEVICE_SYSTEM, would leave each of its parts doubtful.
         --
         is
            use ada.Strings.fixed;

            CPP    : constant Boolean := is_CPP or else the_Headers (Filename).is_CPP;
            Known  : Header.Known_Macros;
            Values : Header.Name_Set;     -- Each value which a definition may give it.


            procedure add_Values (Name : in     String;
                                  Text : in     String;
                                  Into : in out Header.Name_Set)
            --
            -- Those of the definitions of the Name which the Text, a header as swig4ada sees it, has.
            --
            is
               Blanks : constant ada.Strings.maps.Character_set := ada.Strings.maps.to_Set (' ' & HT);

               First : Positive := Text'First;
               Last  : Natural;
            begin
               while First <= Text'Last
               loop
                  Last := Index (Text, [1 => LF], From => First);
                  Last := (if Last = 0 then Text'Last else Last - 1);

                  declare
                     Line : constant String := trim (Text (First .. Last), Blanks, Blanks);
                  begin
                     if         Line'Length > 1
                       and then Line (Line'First) = '#'
                     then
                        declare
                           Directive : constant String := trim (Line (Line'First + 1 .. Line'Last), Blanks, Blanks);
                           Rest      : constant String := (if Directive'Length > 6 and then Head (Directive, 6) = "define"
                                                           then trim (Directive (Directive'First + 6 .. Directive'Last), Blanks, Blanks)
                                                           else "");
                        begin
                           if         Rest'Length > Name'Length
                             and then Head (Rest, Name'Length) = Name
                             and then Rest (Rest'First + Name'Length) in ' ' | HT
                           then
                              Into.include (trim (Rest (Rest'First + Name'Length .. Rest'Last), Blanks, Blanks));
                           end if;
                        end;
                     end if;
                  end;

                  First := Last + 2;
               end loop;
            end add_Values;


            function Values_of (Name : in String;   Own_Ahead : in Boolean) return Header.Name_Set
            --
            -- Those of the definitions of the Name which the headers visited may give it, as
            -- swig4ada sees them, each with the Known, but its own macros where not Own_Ahead.
            --
            is
               Result : Header.Name_Set;
            begin
               for Each of Visited
               loop
                  if the_Headers (Each).Macros.contains (Name)
                  then
                     if Own_Ahead
                     then
                        add_Values (Name, Header.as_Seen (text_File.load (Each), CPP, (if asks_Home (Each, Known) then Header.at_Home (Known, Each) else Known)), Into => Result);

                     else
                        declare
                           Ahead : Header.Known_Macros := Known;
                        begin
                           Ahead.Names.difference (the_Headers (Each).Macros);

                           for Other of Visited     -- As another may define them ahead of it.
                           loop
                              if Other /= Each
                              then
                                 Ahead.Names.union (the_Headers (Other).Macros.intersection (the_Headers (Each).Macros));
                              end if;
                           end loop;

                           for Defined in Known.Predefined.iterate
                           loop
                              Ahead.Names.include (Header.Definition_Maps.Key (Defined));
                           end loop;

                           add_Values (Name, Header.as_Seen (text_File.load (Each), CPP, (if asks_Home (Each, Ahead) then Header.at_Home (Ahead, Each) else Ahead)), Into => Result);
                        end;
                     end if;
                  end if;
               end loop;

               return Result;
            end Values_of;


            function expanded (Text : in String;   Depth : in Natural) return String
            --
            -- The Text, the inside of the brackets of a computed include, with each macro which
            -- the headers visited define expanded (Values_of), else "" where one has no value or
            -- more than one, or is too deep.
            --
            is
               function is_Start (Each : in Character) return Boolean
               is (Each in 'a' .. 'z' | 'A' .. 'Z' | '_');

               function is_Part (Each : in Character) return Boolean
               is (is_Start (Each) or else Each in '0' .. '9');

               Result : unbounded_String;
               First  : Positive := Text'First;
               Last   : Natural;
            begin
               if Depth > 9
               then
                  return "";
               end if;

               while First <= Text'Last
               loop
                  if         is_Start (Text (First))
                    and then (First = Text'First or else not is_Part (Text (First - 1)))
                  then
                     Last := First;

                     while Last < Text'Last and then is_Part (Text (Last + 1))
                     loop
                        Last := Last + 1;
                     end loop;

                     declare
                        Name : constant String := Text (First .. Last);
                     begin
                        if (for some Each of Visited => the_Headers (Each).Macros.contains (Name))
                        then
                           declare
                              Values : constant Header.Name_Set := Values_of (Name, Own_Ahead => False);
                           begin
                              if Natural (Values.Length) /= 1
                              then
                                 return "";
                              end if;

                              declare
                                 Value : constant String := expanded (Values.first_Element, Depth + 1);
                              begin
                                 if Value = ""
                                 then
                                    return "";
                                 end if;

                                 append (Result, Value);
                              end;
                           end;

                        else
                           append (Result, Name);
                        end if;
                     end;

                     First := Last + 1;

                  else
                     append (Result, Text (First));
                     First := First + 1;
                  end if;
               end loop;

               return to_String (Result);
            end expanded;

         begin
            Known.Predefined := Compiler.swig_compiler_Macros (CPP);

            if Known.Predefined.is_Empty
            then
               Known.Predefined := Compiler.swig_platform_Macros;
            end if;

            for Each in Known.Predefined.iterate
            loop
               Known.Names.include (Header.Definition_Maps.Key (Each));
            end loop;

            for Each of Visited
            loop
               Known.Names.union (the_Headers (Each).Macros);
            end loop;

            Known.is_Whole := Modules.is_Empty;     -- As a module may define any.

            Values := Values_of (Macro, Own_Ahead => True);

            if Natural (Values.Length) = 1
            then
               declare
                  Given : constant String := Values.first_Element;
                  Value : constant String := (if         Given'Length > 2
                                                and then Given (Given'First) = '<'
                                                and then Given (Given'Last)  = '>'
                                              then '<' & expanded (Given (Given'First + 1 .. Given'Last - 1), Depth => 0) & '>'
                                              else Given);
               begin
                  if         Value'Length > 2
                    and then (   (Value (Value'First) = '"' and then Value (Value'Last) = '"')
                              or (Value (Value'First) = '<' and then Value (Value'Last) = '>'))
                    and then Index (Value (Value'First + 1 .. Value'Last - 1), ada.Strings.maps.to_Set ("""<> " & HT)) = 0
                  then
                     return Value;
                  end if;
               end;
            end if;

            return "";
         end computed_Name;


         function computed (the_Include : in Header.Include;   Number : in Positive) return Header.Include
         --
         -- The Include, and where it is computed, of a macro (Header.Include.Macro), as boost/
         -- config.hpp's '#include BOOST_PLATFORM_CONFIG', with the name which the macro gives it
         -- (computed_Name), which is kept in the header, so that the draft follows it as any other:
         -- swig4ada does not follow it either, so the draft names the header, as a compiler would
         -- read it there, as boost's platform/linux.hpp, which defines BOOST_HAS_UNISTD_H and
         -- includes detail/posix_features.hpp, of BOOST_HAS_PTHREADS. Where it is doubtful but for
         -- whether the macro is defined, as within '#ifdef BOOST_PLATFORM_CONFIG', it is not, as
         -- the macro is.
         --
         is
            Macro : constant String := to_String (the_Include.Macro);
         begin
            if Macro = "" or else the_Include.Name /= ""     -- Not computed, or found already.
            then
               return the_Include;
            end if;

            declare
               Name   : constant String          := computed_Name (Macro);
               Needed : constant Header.Name_Set := Header.needed_Names (the_Include);
            begin
               if Name = ""
               then
                  return the_Include;
               end if;

               return Result : Header.Include := the_Include
               do
                  Result.Name      := to_unbounded_String (Name (Name'First + 1 .. Name'Last - 1));
                  Result.is_Quoted := Name (Name'First) = '"';

                  if         Result.is_Doubtful
                    and then Natural (Needed.Length) = 1
                    and then Needed.contains (Macro)
                    and then the_Include.value_Condition = ""
                  then
                     Result.is_Doubtful := False;
                  end if;

                  the_Headers (Filename).Includes (Number) := Result;
               end return;
            end;
         end computed;


         procedure visit_Includes (are_Late : in Boolean)
         is
            the_Includes : constant Header.Include_Vector := the_Headers (Filename).Includes;     -- A copy, as the visits add to the headers.
         begin
            for Number in the_Includes.first_Index .. the_Includes.last_Index
            loop
               declare
                  Each : constant Header.Include := computed (the_Includes (Number), Number);


                  function is_Late (Found : in String) return Boolean
                  --
                  -- Whether the include comes after most of the declarations of the header, so is
                  -- visited after the header is ordered, as one of an '.inl' at its end, which
                  -- uses them; but not where the header which it includes defines a macro that
                  -- this one has where only a macro may be (Header.Item.odd_Names), or calls where
                  -- a declaration begins (called_Names), as swig4ada reads each header whole, so
                  -- would come to the name undefined: H5public.h includes H5api_adpt.h after most
                  -- of its declarations, and 'H5_DLLVAR bool H5_libinit_g;' after that, and boost's
                  -- archive/basic_archive.hpp includes serialization/level.hpp, and then calls its
                  -- 'BOOST_CLASS_IMPLEMENTATION (T, E)'.
                  --
                  is
                  begin
                     if not Each.is_Late
                     then
                        return False;
                     end if;

                     load (Found);

                     return not (        (for some Odd in the_Headers (Filename).odd_Names.iterate
                                            => the_Headers (Found).Macros.contains (Header.Definition_Maps.Key (Odd)))
                                 or else (for some Called in the_Headers (Filename).called_Names.iterate
                                            => the_Headers (Found).Macros.contains (Header.Definition_Maps.Key (Called))));
                  end is_Late;


                  function is_Undoing (Found : in String) return Boolean
                  --
                  -- A header which but undefines macros undoes one which defines them, as upb's
                  -- port/undef.inc does port/def.inc, each of which a header includes around its
                  -- declarations, which use the macros. swig4ada reads a file once, so the macros
                  -- would be gone before the first header which uses them.
                  --
                  is
                  begin
                     load (Found);
                     return the_Headers (Found).is_Undoing and then not Chosen.contains (Found);
                  end is_Undoing;

               begin
                  if         (Each.is_Late or else not are_Late)     -- As one which is not is visited ahead of the header (is_Late).
                    and then not Each.in_Declaration                 -- As it is a part of that, not a header of its own.
                    and then not (for some Macro in Macros   .iterate => Header.hides (Header.Definition_Maps.Key (Macro), Each))
                    and then not (for some Macro in gcc_Ahead.iterate => Header.hides (Header.Definition_Maps.Key (Macro), Each))
                    and then not (for some Name of Header.hiding_Names (Each) => is_Defined (Name, Includer => Filename,     -- As one ordered has.
                                                                                                         Plainly  => True))
                    and then not is_Unread (Each, Includer => Filename, Given => Macros)
                    and then Decision_of (Number) /= not_Seen     -- As swig4ada does not see it, with the macros of the C++ library.
                  then
                     declare
                        Found : constant String := found_Header (Each, Includer => Filename);
                     begin
                        if Found = ""
                        then
                           null;

                        elsif         Each.is_Doubtful
                             and then not Chosen.contains (Found)
                             and then not (for some Name of Header.needed_Names (Each) =>        Macros.contains (Name)
                                                                                  or else gcc_Ahead.contains (Name)
                                                                                  or else is_Defined (Name, Includer => Filename)
                                                                                  or else is_Decided (Name))
                             and then not is_Likely (Each, Includer => Filename, Given => Macros)
                             and then Decision_of (Number) /= sure_Seen     -- As swig4ada is sure to see it, with the macros of the C++ library.
                             and then not is_Seen   (Each, Includer => Filename, Given => Macros)
                        then
                           if Each.is_Late = are_Late
                           then
                              add (Found, To => Doubtful);
                              Passed_over.append (Passing' (to_unbounded_String (Filename), to_unbounded_String (Found), Each, Macros));
                           end if;

                        elsif is_Undoing (Found)     -- After the doubtful, as a header which is not followed need not be read.
                        then
                           note (Found, Under => Filename, Within => Left_out);

                        elsif is_Late (Found) /= are_Late
                        then
                           null;

                        else
                           note (Filename, Under => Found, Within => Includers);

                           declare
                              Passed : Header.Definition_Map := Inherited;     -- With those which this header defines ahead of the include, in place of any of their names.
                           begin
                              for Each in Header.given_Macros (the_Headers (Filename), Number).iterate
                              loop
                                 Passed.include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
                              end loop;

                              decide (Passed, By => Filename);

                              visit (Found, Includer  => Filename,
                                            Include   => Number,
                                            Inherited => Passed);
                           end;
                        end if;
                     end;
                  end if;
               end;
            end loop;
         end visit_Includes;


         procedure visit_All
         is
         begin
            visit_Includes (are_Late => False);

            if not Ordered.contains (Filename)     -- As where it was visited again meanwhile.
            then
               Ordered.append (Filename);
               Given  .insert (Filename, Macros);

               if         Includer not in "" | Filename
                 and then the_Headers (Includer).Includes (Include).Scope /= ""
               then
                  Scoped.insert (Filename, ada.Strings.unbounded.to_String (the_Headers (Includer).Includes (Include).Scope));
               end if;

               for Each in Used.iterate
               loop
                  Given (Filename).include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
               end loop;

               for Macro of the_Headers (Filename).sure_Macros
               loop
                  if not Sure_In.contains (Macro)
                  then
                     Sure_In.insert (Macro, Filenames.Vectors.empty_Vector);
                  end if;

                  Sure_In (Macro).append (Filename);
               end loop;

               for Macro of the_Headers (Filename).Macros        loop   note_Defining (Macro, Number => Ordered.last_Index);   end loop;
               for Macro of the_Headers (Filename).undone_Macros loop   note_Defining (Macro, Number => Ordered.last_Index);   end loop;
            end if;

            visit_Includes (are_Late => True);
         end visit_All;

      begin
         if         Visited.contains (Filename)
           and then (Ordered.contains (Filename) or else Revisited.contains (Filename))
         then
            return;     -- As nothing more is to be done.
         end if;

         load (Filename);

         if Includer not in "" | Filename
         then
            Macros := Header.given_Macros (the_Headers (Includer), Include,
                                           Names => the_Headers (Filename).tested_Names);
            decide (Macros, By => Includer);

            for Each in Inherited.iterate
            loop
               declare
                  Name : constant String := Header.Definition_Maps.Key (Each);
               begin
                  if        the_Headers (Filename).Macros.contains (Name)
                    or else Macros.contains (Name)
                  then
                     null;

                  elsif the_Headers (Filename).tested_Names.contains (Name)
                  then
                     Macros.insert (Name, Header.Definition_Maps.Element (Each));

                  elsif the_Headers (Filename).Names.contains (Name)
                  then
                     Used.insert (Name, Header.Definition_Maps.Element (Each));
                  end if;
               end;
            end loop;
         end if;

         if not Visited.contains (Filename)
         then
            Visited.append (Filename);     -- Before its includes are visited, as they may include it.
            visited_Names.union (the_Headers (Filename).Macros);
            read_Library;
            visit_All;

         elsif         not Macros   .is_Empty
              and then not Ordered  .contains (Filename)
              and then not Revisited.contains (Filename)
         then
            Revisited.append (Filename);
            read_Library;
            visit_All;
         end if;
      end visit;


      procedure bind (Filename : in String)
      --
      -- Adds the header to 'Bound', with those which it is there to gather together. These are
      -- all which a bare header includes, and those which another includes at its end.
      --
      is
         the_Header : constant Header.item := the_Headers (Filename);
      begin
         if not Bound.contains (Filename)
         then
            Bound.append (Filename);

            for Each of the_Header.Includes
            loop
               if Each.is_Late or else the_Header.is_Bare
               then
                  declare
                     Found : constant String := found_Header (Each, Includer => Filename);
                  begin
                     if Ordered.contains (Found)
                     then
                        bind (Found);
                     end if;
                  end;
               end if;
            end loop;
         end if;
      end bind;


      function is_Imported (Filename : in String) return Boolean
      --
      -- A header which was not chosen, and which defines no structure nor enumeration with a
      -- name. One which does is bound, with its functions, as those which go with the types of
      -- the library (fann.h's fann_data.h and fann_train.h), but where only_Chosen. An
      -- '%import' binds its types in full, with the members of its classes; swig4ada before
      -- 2026-12-18 bound the record of such a structure with no members, and such an
      -- enumeration with no literal but 'nil', which was the first reason for the rule.
      --
      is
      begin
         return not (        Bound.contains (Filename)
                     or else (        not only_Chosen
                              and then (        the_Headers (Filename).has_Structures
                                        or else the_Headers (Filename).has_Enumerations)));
      end is_Imported;


      ahead_of_Headers : Header.Known_Macros;     -- The macros which may be defined ahead of the headers, by the options, the draft and its modules.
      SWIG_Erring      : unbounded_String;        -- A header which stops swig4ada at an '#error' where SWIG is defined, so that the draft undefines it (find_own_Errors), else "".
      the_Standard     : unbounded_String;        -- The option of the standard of the language which swig4ada is to be given (choose_Standard), or "".
      is_Compilers     : Boolean := False;        -- Whether that is the compiler's own, as the headers need no other.
      the_Features     : Filenames.Vector;        -- The options which define the macros of the features of the C library which the headers define (choose_Features),
      feature_Headers  : Filenames.Vector;        -- and the header which defines each.
      of_Platform      : constant Boolean := not Compiler.swig_platform_Macros.is_Empty;     -- Whether swig4ada is to be given '-platform-macros', as it knows it.


      package Name_Set_Maps is new ada.Containers.indefinite_ordered_Maps (String, Header.Name_Set, "=" => Header.Name_Sets."=");

      Defined_In : Name_Set_Maps.Map;     -- The macros which each header defines (Header.defined_Names), as the draft reads them more than once.
      Used_Of    : Name_Set_Maps.Map;     -- Of each of the Added, the names of its which the others use (find_Missing),
      Used_Under : Name_Set_Maps.Map;     -- and of each which the code includes, with those of the Added which it includes (order).
      Hosts      : Name_Set_Maps.Map;     -- Of each of the Added which includes chosen headers that include nothing, those headers, by their names (find_Includers).

      Outside         : Filenames.Vector;      -- The includes of other libraries' headers, by their names, whose names the chosen use without including them, which are included ahead of the Added (find_Missing),
      Outside_Used    : Name_Set_Maps.Map;     -- the names of each which the others use,
      Outside_Folders : Filenames.Vector;      -- and the folders which a compiler is to be given for them.

      Umbrellas   : Header.Definition_Map;     -- The macros without which the headers stop at an '#error', each to its definition (find_Umbrellas),
      Umbrella_Of : Header.Definition_Map;     -- and of each, the header which defines it ahead of including the others.

      Hidden        : Name_Set_Maps.Map;     -- Of each header which declares functions that macros of their names hide, those (find_Hidden).
      the_Libraries : unbounded_String;      -- Those which the draft is to be linked with (Libraries).
      needed_Packages : Filenames.Vector;    -- Those whose folders find_Folders gives, as the library of the headers needs theirs.


      procedure add_defined (Filename : in String;   To : in out Header.Name_Set)
      --
      -- Adds those which the header defines.
      --
      is
      begin
         if not Defined_In.contains (Filename)
         then
            Defined_In.insert (Filename, Header.defined_Names (text_File.load (Filename)));
         end if;

         To.union (Defined_In (Filename));
      end add_defined;


      Library_In : Name_Set_Maps.Map;     -- The macros of the compiler's C++ library which each header's includes may define, by its name and standard.


      function library_Names (Filename : in String;   Ahead : in Header.Known_Macros) return Header.Name_Set
      --
      -- Those which swig4ada may define where the header includes one of the compiler's C++
      -- library (Header.library_Names), under the standard of the Ahead, as they are then
      -- defined for the headers after it too.
      --
      is
         use type Header.Library_Function;

         Key : constant String := Filename & Ahead.CPP_Version'Image;
      begin
         if Ahead.Library = null     -- As in C, or where swig4ada knows not '-compiler-macros'.
         then
            return Header.Name_Sets.empty_Set;

         elsif not Library_In.contains (Key)
         then
            Library_In.insert (Key, Header.library_Names (the_Headers (Filename),
                                                          (if the_Headers (Filename).tested_Names.contains ("__has_include")
                                                           then text_File.load (Filename)     -- As it is read only then.
                                                           else ""),
                                                          Ahead));
         end if;

         return Library_In (Key);
      end library_Names;


      function Defines (Filename : in String) return Header.Definition_Map
      --
      -- Those of the macros given to the header (visit) which the draft is to define around it:
      -- each which decides whether more of it than its includes is seen (Header.deciding_Names),
      -- as one which but guards an include, as Qt's QGLOBAL_H, changes nothing which swig4ada
      -- sees, as it follows no include; and each which its code uses, as X11's Intrinsic.h
      -- defines 'externalref' as 'extern' ahead of including X11/Core.h, which declares
      -- 'externalref WidgetClass coreWidgetClass;', at which swig4ada stopped, as it comes to
      -- Core.h first, but not one which only the bodies of its macros name, as those may be
      -- expanded elsewhere (ICU's utf16.h names the U_IS_SURROGATE which utf.h defines ahead of
      -- including it), unless its own code expands them (Header.Item.body_Names, as of clang's
      -- DeclNodes.inc); and which may not be defined ahead of the headers already, nor does a
      -- header ahead of it define outside any doubtful part, as fann's floatfann.h does
      -- FANN_INCLUDE ahead of fann.h, as to undefine it after would undo that.
      --
      is
         function is_Defined (Macro : in String) return Boolean
         is
         begin
            if ahead_of_Headers.Names.contains (Macro)
            then
               return True;
            end if;

            for Each of Ordered
            loop
               exit when Each = Filename;

               if        the_Headers (Each).sure_Macros.contains (Macro)
                 or else (         Decided_In.contains (Each)     -- As swig4ada reads it with the macros of the C++ library.
                          and then Decided_In (Each).contains (Macro)
                          and then is_Decided (Macro))
               then
                  return True;
               end if;
            end loop;

            return False;
         end is_Defined;

         the_Header : Header.Item renames the_Headers (Filename);
         Result     : Header.Definition_Map;
      begin
         for Each in Given (Filename).iterate
         loop
            declare
               Name : constant String := Header.Definition_Maps.Key (Each);
            begin
               if         (        the_Header.deciding_Names.contains (Name)
                           or else (             the_Header.Names     .contains (Name)
                                    and then not the_Header.body_Names.contains (Name)))
                 and then not is_Defined (Name)
               then
                  Result.insert (Name, Header.Definition_Maps.Element (Each));
               end if;
            end;
         end loop;

         return Result;
      end Defines;


      function is_CPP return Boolean
      is
      begin
         return (for some Each of Ordered =>        the_Headers (Each).is_CPP
                                            or else ada.Directories.Extension (Each) in "hh" | "hpp" | "hxx" | "h++" | "H");
      end is_CPP;


      function as_CPP return Boolean
      --
      -- Whether swig4ada is to read the draft as C++ ('-c++'), as it does a module of C++ too.
      --
      is (is_CPP or else (for some Each of Modules => Each.is_CPP));


      function so_Far_CPP return Boolean
      is (        as_CPP
          or else (for some Each of Visited =>         the_Headers.contains (Each)
                                               and then (        the_Headers (Each).is_CPP
                                                         or else ada.Directories.Extension (Each) in "hh" | "hpp" | "hxx" | "h++" | "H")));


      function of_Compiler return Boolean
      --
      -- Whether swig4ada is to be given '-compiler-macros', as it knows it, which defines gcc's
      -- macros of the compiler ('__GNUC__') and of the platform, so that it sees what a header
      -- has for gcc, which compiles the wrapper.
      --
      is (not Compiler.swig_compiler_Macros (as_CPP).is_Empty);


      function library_Name return String
      --
      -- That of the folder which has the headers when there are several, or there is one but to
      -- gather the others, such as <foo/all.h>.
      --
      is
         use ada.Directories;

         First     : constant String  := Chosen.first_Element;
         is_Folder : constant Boolean :=          Subfolder (First) /= ""
                                         and then (        Natural (Chosen.Length) > 1
                                                   or else the_Headers (First).is_Bare)
                                         and then (for all Each of Chosen => Subfolder (Each) = Subfolder (First));

         Name      : constant String  := to_Identifier (if    Named /= "" then Named
                                                        elsif is_Folder   then Subfolder (First)
                                                        else                   base_Name (First));


         function is_Taken (Module : in swig4ada_GUI.Module.item) return Boolean
         is (        ada.Strings.equal_case_insensitive (base_Name (to_String (Module.Filename)), Name)
             or else ada.Strings.equal_case_insensitive (to_String (Module.Name), Name & "_c"));

      begin
         if (for some Each of Modules => is_Taken (Each))
         then   return Name & "_2";
         else   return Name;
         end if;
      end library_Name;


      function Libraries return String
      --
      -- Those to link the binding with, so that Compile tells of what they lack, as pkg-config
      -- gives them ('-lxml2'), else "". Of the packages whose own folders have a chosen header
      -- (pkg_Config.Packages_having: libxml-2.0's /usr/include/libxml2), then of those whose
      -- name is that of a chosen header, of a folder of it below its root, or of its root
      -- (Packages_named: 'zlib' of zlib.h, 'libcurl' of curl/curl.h, 'flac++' of FLAC++/all.h,
      -- 'sdl2' of /usr/include/SDL2), then of a library of such a name which gcc finds, as
      -- libleveldb.so of leveldb/db.h, which has no package, the library which exports the most
      -- of what the chosen headers declare is found, whose symbols must define some of it
      -- (Exports.Exported), as a name may be another library's: 'x264' is as near 'X11' as
      -- 'x11'. The package which gives it with the fewest others is chosen, as SDL2_ttf's
      -- package gives /usr/include/SDL2 too, and the libraries of SDL2, which it requires; else
      -- the library, as a package gives those which its library needs, as glibmm-2.68 does
      -- glib's. What the headers declare is each name which they declare with its scopes, and
      -- each word of them, as png declares its functions by a macro ('PNG_EXPORT (1,
      -- png_uint_32, png_access_version_number, (void));'); of those which the draft binds,
      -- where the chosen declare nothing themselves but include those which do, as FLAC++/all.h.
      -- Then, while a header which the draft binds declares names none of which the libraries so
      -- far export, the library which exports the most of what such headers declare (not their
      -- words) is found alike, of the packages and libraries of those headers too, and of the
      -- packages which those chosen require only for their own library
      -- (pkg_Config.private_Requirements), and those which give it are added, less any given
      -- already: Xcursor.h includes X11/Xlib.h, whose functions are in libX11, of x11, which the
      -- package xcursor requires only for its own library, so does not give; Xpresent.h includes
      -- X11/extensions/sync.h, whose functions are in libXext, of xext, which only that tells
      -- of; bullet's b3CpuRigidBodyPipeline.h includes the headers of Bullet3Common, whose
      -- library has no package. Not where a header of which they export some declares what they
      -- do not, as a function for another platform or an inline one, which another version of
      -- the library may export: SDL2's SDL_system.h has those of Windows and Android, which
      -- libSDL3 exports. Where those of their names export none of what the chosen headers
      -- declare, the libraries of the system are looked in (add_Exporter), and then for the
      -- others too.
      --
      is
         use type ada.Containers.Count_Type;

         type Candidate is
            record
               Libraries    : unbounded_String;     -- As pkg-config gives them, or '-l' and a name,
               Package_Name : unbounded_String;     -- of the package, else "",
               Files        : Filenames.Vector;     -- and those of them which the linker finds.
            end record;

         package Candidate_Vectors is new ada.Containers.Vectors (Positive, Candidate);
         package Name_Set_Vectors  is new ada.Containers.Vectors (Positive, Header.Name_Set, "=" => Header.Name_Sets."=");
         package Export_Maps       is new ada.Containers.indefinite_ordered_Maps (String, Header.Name_Set, "=" => Header.Name_Sets."=");

         chosen_Names : Filenames.Vector;              -- Those which a package or a library may have, nearest first, of the chosen headers,
         other_Names  : Filenames.Vector;              -- and of the others which the draft binds.
         Candidates   : Candidate_Vectors.Vector;      -- The packages, or libraries, which may be those of the headers.
         Declared     : Header.Name_Set;               -- What the chosen headers declare,
         all_Names    : Header.Name_Set;               -- and what all which the draft binds do.
         Scoped       : Natural := 0;                  -- How many of the Declared are of declarations.
         its_Names    : Name_Set_Vectors.Vector;       -- Those which each header which the draft binds declares,
         its_Files    : Filenames.Vector;              -- and that header.
         its_Exports  : Export_Maps.Map;               -- Those of the all_Names which each file of the Candidates exports.

         chosen_Numbers : Filenames.Vector;     -- The numbers of the names of the chosen headers (Numbers), as 'KF6' has '6'.


         procedure add (Libraries : in String;   Package_Name : in String := "")
         is
         begin
            if         Libraries /= ""
              and then not (for some Each of Candidates => Each.Libraries = Libraries)
            then
               Candidates.append (Candidate'(to_unbounded_String (Libraries), to_unbounded_String (Package_Name), Files_of (Libraries)));

               -- A library of a name is given with the packages whose Libs name it first, as their
               -- own (pkg_Config.Packages_giving), as one of them, which gives those of the packages
               -- which it requires too, is chosen ahead of it (better): adwaita-qt6 gives
               -- -ladwaitaqt6, of AdwaitaQt6/adwaita.h, with Qt6's, and no name of the header leads
               -- to it, as its stem is 'adwaita-qt'.
               --
               if         Package_Name = ""
                 and then Libraries'Length > 2
                 and then Libraries (Libraries'First .. Libraries'First + 1) = "-l"
                 and then ada.Strings.fixed.Index (Libraries, " ") = 0
               then
                  for Each of pkg_Config.Packages_giving (Libraries (Libraries'First + 2 .. Libraries'Last))
                  loop
                     add (pkg_Config.Libraries_of (Each), Each);
                  end loop;
               end if;
            end if;
         end add;


         procedure add_Package (Package_Name : in String)
         is
         begin
            add (pkg_Config.Libraries_of (Package_Name), Package_Name);
         end add_Package;


         -- Those of the names which have been added, as to look for each in a vector took 0.1 s of
         -- a draft of a thousand headers.
         --
         Noted : Header.Name_Set;

         procedure add_Names (Filename : in String;   of_Chosen : in Boolean;   To : in out Filenames.Vector)
         --
         -- The packages whose own folders have the header, and the names of the header, of its
         -- folders below its root, and of its root, each once.
         --
         is
            Root  : constant String := Root_of (Filename, of_Chosen);
            Short : constant String := Filename (Filename'First + Root'Length + 1 .. Filename'Last);     -- As from the root.
            First : Positive        := Short'First;


            procedure add_Name (Name : in String)
            is
            begin
               if not Noted.contains (Name)
               then
                  Noted.insert (Name);
                  To   .append (Name);
               end if;
            end add_Name;

         begin
            for Package_Name of pkg_Config.Packages_having (Filename)
            loop
               add_Package (Package_Name);
            end loop;

            add_Name (ada.Directories.base_Name (Filename));

            for Last in Short'Range
            loop
               if Short (Last) = '/'
               then
                  add_Name (Short (First .. Last - 1));
                  First := Last + 1;
               end if;
            end loop;

            if not Filenames.system_Folders.contains (Root)
            then
               add_Name (ada.Directories.simple_Name (Root));
            end if;
         end add_Names;


         procedure add_Candidates (Names : in Filenames.Vector)
         --
         -- The packages of the Names, then the libraries of them which gcc finds.
         --
         is
         begin
            for Each of Names
            loop
               for Package_Name of pkg_Config.Packages_named (Each)
               loop
                  add_Package (Package_Name);
               end loop;
            end loop;

            for Each of Names
            loop
               for Name of Filenames.Vector'[Each, ada.Characters.handling.to_Lower (Each)]
               loop
                  if Compiler.library_File (Name, Folders => Filenames.Vectors.empty_Vector) /= ""
                  then
                     add ("-l" & Name);
                  end if;
               end loop;
            end loop;
         end add_Candidates;


         procedure add_Declared (Filename   : in     String;
                                 To         : in out Header.Name_Set;
                                 Scoped     : in out Natural;
                                 with_Words : in     Boolean := True)
         is
            Text   : constant String          := text_File.load (Filename);
            Scopes : constant Header.Name_Set := Declaration.declared_Names (Declaration.Uses (Text), Plain => "");
         begin
            Scoped := Scoped + Natural (Scopes.Length);
            To.union (Scopes);
            its_Names.append (Scopes);
            its_Files.append (Filename);

            if with_Words
            then
               To.union (words_Of (Text));
            end if;
         end add_Declared;


         function better (Left, Right : in Candidate) return Boolean
         --
         -- Whether the Left is to be chosen ahead of the Right: a package, then the fewest files.
         --
         is (        (Left.Package_Name /= "" and Right.Package_Name = "")
             or else ((Left.Package_Name = "") = (Right.Package_Name = "") and then Left.Files.Length < Right.Files.Length));


         function best_Of (Wanted : in Header.Name_Set) return Natural
         --
         -- The candidate which gives the library that exports the most of the Wanted, best, else 0.
         --
         is
            Best_File  : unbounded_String;
            Best_Count : Natural := 0;
            Result     : Natural := 0;
         begin
            for Each of Candidates
            loop
               for File of Each.Files
               loop
                  declare
                     its_Count : Natural := 0;
                  begin
                     for Name of its_Exports (File)
                     loop
                        if Wanted.contains (Name)
                        then
                           its_Count := its_Count + 1;
                        end if;
                     end loop;

                     if its_Count > Best_Count
                     then
                        Best_File  := to_unbounded_String (File);
                        Best_Count := its_Count;
                     end if;
                  end;
               end loop;
            end loop;

            for Each in Candidates.first_Index .. Candidates.last_Index     -- None has it where none exports any.
            loop
               if         Candidates (Each).Files.contains (to_String (Best_File))
                 and then (Result = 0 or else better (Candidates (Each), Candidates (Result)))
               then
                  Result := Each;
               end if;
            end loop;

            return Result;
         end best_Of;


         procedure read_Exports
         --
         -- Those of each file of the Candidates which have not been read.
         --
         is
         begin
            for Each of Candidates
            loop
               for File of Each.Files
               loop
                  if not its_Exports.contains (File)
                  then
                     its_Exports.insert (File, Exports.Exported (all_Names, Library => File));
                  end if;
               end loop;
            end loop;
         end read_Exports;


         others_Read  : Boolean := False;     -- Whether the headers which the draft binds but the chosen have been.
         other_Scoped : Natural := 0;         -- How many of what they declare are of declarations.


         function is_Other (Filename : in String) return Boolean
         --
         -- A header which the draft binds, but the chosen: one which it includes, or in C++ one
         -- which it imports that defines a structure, as an '%import' binds the functions of its
         -- classes, whose code may call the library's, as where only the chosen headers' own are
         -- bound (Bullet3Common's b3ProfileZone, whose destructor calls b3LeaveProfileZone).
         --
         is (        not Chosen.contains (Filename)
             and then (        not is_Imported (Filename)
                       or else (as_CPP and then the_Headers (Filename).has_Structures)));


         procedure read_Others (with_Words : in Boolean := False)
         --
         -- What the headers which the draft binds, but the chosen, declare, once. Only where it is
         -- needed, as to read the thousand or so of each draft of TensorFlow's xla, none of which
         -- gets a library, made drafting take 60% longer; and their words only where they are
         -- gathered, as only they decide the first library.
         --
         is
         begin
            if not others_Read
            then
               others_Read := True;

               for Each of Ordered
               loop
                  if is_Other (Each)
                  then
                     add_Declared (Each, To => all_Names, Scoped => other_Scoped, with_Words => with_Words);
                  end if;
               end loop;

               its_Exports.clear;     -- As those read are of fewer names.
            end if;
         end read_Others;


         is_Sought  : Boolean := False;     -- Whether the libraries of the system have been looked in (add_Exporter),
         Content_Of : Name_Set_Maps.Map;   -- and of each header looked in for it, the functions and variables which it declares.


         procedure add_Exporter (Headers : in Filenames.Vector)
         --
         -- The library of the folders in which the linker looks, those which the packages give
         -- ('-L', as /opt/cuda/lib), and those within them, which exports the most of the
         -- functions and variables which the Headers declare, as swig4ada sees them
         -- (Declaration.Contents), but those which they define, as an inline function, which no
         -- library exports (most of upb's), and those which the C library exports, as every program links
         -- with it, where it exports at least half of them, and more than the C library does, as
         -- the name of no package nor library leads to it: H5Gpublic.h's are in libhdf5,
         -- tclIntDecls.h's in libtcl, and those of mbedtls3/mbedtls/aes.h in /usr/lib/mbedtls3's
         -- libmbedcrypto (Exports.Exporters); but glibc's argp.h is of none, though man-db's own
         -- copy of argp exports the three inline functions of it which glibc does not. Of those
         -- which export as many, one of a folder of a name of the chosen headers (chosen_Names), as
         -- libmbedcrypto of mbedtls 2 and 4 export as many as that of /usr/lib/mbedtls3; then the
         -- nearest by name (Nearness), as libdoublefann exports as many as libfann of
         -- fann_cascade.h; then that whose name has the most of the numbers of the names of the
         -- chosen headers, less those which they have not (number_Fit), as libKF5KIOCore exports
         -- as many as libKF6KIOCore of KF6/KIOCore/kio/chmodjob.h; then one of a folder in which
         -- the linker looks, rather than of one within it, which may be a program's own, as
         -- /usr/lib/man-db; then that of the shortest name. It is given with its folder ('-L')
         -- where the linker would find another of its name first, or none.
         --
         is
            Sought : Header.Name_Set;


            function in_Named (File : in String) return Boolean
            --
            -- Whether the library is in a folder of a name of the chosen headers, case ignored.
            --
            is
               Folder : constant String := ada.Characters.handling.to_Lower (ada.Directories.simple_Name (ada.Directories.containing_Directory (File)));
            begin
               return (for some Each of chosen_Names => ada.Characters.handling.to_Lower (Each) = Folder);
            end in_Named;


            function Nearness (File : in String) return Natural
            --
            -- The most characters which the stem of the name of the library (pkg_Config.stem_Of)
            -- and that of a name of the chosen headers begin alike.
            --
            is
               Stem : constant String  := pkg_Config.stem_Of (ada.Directories.base_Name (File));
               Most :          Natural := 0;
            begin
               for Each of chosen_Names
               loop
                  declare
                     its_Stem : constant String  := pkg_Config.stem_Of (Each);
                     Count    :          Natural := 0;
                  begin
                     while     Count < Stem'Length
                       and then Count < its_Stem'Length
                       and then Stem (Stem'First + Count) = its_Stem (its_Stem'First + Count)
                     loop
                        Count := Count + 1;
                     end loop;

                     Most := Natural'Max (Most, Count);
                  end;
               end loop;

               return Most;
            end Nearness;


            Linked        : constant Filenames.Vector := Compiler.library_Folders;


            function is_Linked (File : in String) return Boolean
            --
            -- Whether the File is in a folder in which the linker looks.
            --
            is
               Folder : constant String := ada.Directories.full_Name (ada.Directories.containing_Directory (File));
            begin
               return (for some Each of Linked => ada.Directories.exists (Each)
                                          and then ada.Directories.full_Name (Each) = Folder);
            end is_Linked;


            best_File     : unbounded_String;
            best_Count    : Natural := 0;
            best_Named    : Boolean := False;
            best_Nearness : Natural := 0;
            best_Fit      : Integer := 0;
            best_Linked   : Boolean := False;
            C_Count       : Natural;

         begin
            is_Sought := True;

            for Each of Headers
            loop
               if not Content_Of.contains (Each)
               then
                  declare
                     Text        : constant String              := text_File.load (Each);
                     the_Content : constant Declaration.Content := Declaration.Contents (Text, is_CPP);
                     Names       :          Header.Name_Set;
                     Tags        :          Header.Name_Set;     -- Of its structures and enumerations,
                     Defined     :          Header.Name_Set;     -- and of what else it defines, as an inline function, which no library exports.
                  begin
                     for Kind in Declaration.Structures .. Declaration.Enumerations
                     loop
                        for Name of the_Content.Names (Kind)
                        loop
                           Tags.include (Name);
                        end loop;
                     end loop;

                     for Each of Declaration.Uses (Text)
                     loop
                        if Each.is_Definition
                        then
                           for Name of Each.Names
                           loop
                              if not Tags.contains (to_String (Each.Scope) & Name)     -- As C keeps their names apart from those of functions:
                              then                                                       -- nlist.h's 'struct nlist {' and function nlist.
                                 Defined.include (to_String (Each.Scope) & Name);
                              end if;
                           end loop;
                        end if;
                     end loop;

                     for Kind in Declaration.Functions .. Declaration.Variables
                     loop
                        for Name of the_Content.Names (Kind)
                        loop
                           if not Defined.contains (Name)
                           then
                              Names.include (Name);
                           end if;
                        end loop;
                     end loop;

                     Content_Of.insert (Each, Names);
                  end;
               end if;

               Sought.union (Content_Of (Each));
            end loop;

            declare
               of_C : constant Header.Name_Set := Exports.Exported (Sought, Library => Compiler.library_File ("c", Folders => Filenames.Vectors.empty_Vector));
            begin
               C_Count := Natural (of_C.Length);
               Sought.difference (of_C);
            end;

            if Sought.is_Empty
            then
               return;
            end if;

            declare
               use type Filenames.Vector;

               the_Counts : constant Exports.Count_Maps.Map := Exports.Exporters (Sought, Folders => Linked & pkg_Config.packaged_Libraries);
            begin
               for Each in the_Counts.iterate
               loop
                  declare
                     File      : constant String  := Exports.Count_Maps.Key     (Each);
                     Count     : constant Natural := Exports.Count_Maps.Element (Each);
                     is_Named  : constant Boolean := in_Named  (File);
                     is_Near   : constant Natural := Nearness  (File);
                     its_Fit   : constant Integer := number_Fit (File, chosen_Numbers);
                     in_Linked : constant Boolean := is_Linked (File);


                     function is_Better return Boolean
                     --
                     -- Whether it is to be chosen ahead of the best so far.
                     --
                     is
                     begin
                        if    Count     /= best_Count    then   return Count > best_Count;
                        elsif is_Named  /= best_Named    then   return is_Named;
                        elsif is_Near   /= best_Nearness then   return is_Near > best_Nearness;
                        elsif its_Fit   /= best_Fit      then   return its_Fit > best_Fit;
                        elsif in_Linked /= best_Linked   then   return in_Linked;
                        else                                    return   ada.Directories.simple_Name (File)'Length
                                                                       < ada.Directories.simple_Name (to_String (best_File))'Length;
                        end if;
                     end is_Better;

                  begin
                     if         2 * Count >= Natural (Sought.Length)
                       and then is_Better
                     then
                        best_File     := to_unbounded_String (File);
                        best_Count    := Count;
                        best_Named    := is_Named;
                        best_Nearness := is_Near;
                        best_Fit      := its_Fit;
                        best_Linked   := in_Linked;
                     end if;
                  end;
               end loop;
            end;

            if best_Count > C_Count     -- And so more than none.
            then
               declare
                  File  : constant String := to_String (best_File);
                  Name  : constant String := ada.Directories.base_Name (File) (ada.Directories.base_Name (File)'First + 3 .. ada.Directories.base_Name (File)'Last);     -- Less 'lib'.
                  Found : constant String := Compiler.library_File (Name, Folders => Filenames.Vectors.empty_Vector);
               begin
                  if         Found /= ""
                    and then ada.Directories.full_Name (Found) = ada.Directories.full_Name (File)     -- As each follows links.
                  then
                     add ("-l" & Name);
                  else
                     add ("-L" & ada.Directories.containing_Directory (File) & " -l" & Name);
                  end if;
               end;
            end if;
         end add_Exporter;


         Result       : unbounded_String;     -- The words of the libraries chosen so far,
         Taken        : Header.Name_Set;      -- their files,
         Given        : Header.Name_Set;      -- what these export,
         Wanted       : Header.Name_Set;      -- and what the headers declare none of which they export,
         Unserved     : Filenames.Vector;     -- and those headers.
         Best         : Natural;

      begin
         for Each of Chosen
         loop
            add_Names (Each, of_Chosen => True, To => chosen_Names);

            for Number of Numbers (Each)
            loop
               Filenames.add (Number, To => chosen_Numbers);
            end loop;
         end loop;

         add_Candidates (chosen_Names);

         if Candidates.is_Empty
         then
            add_Exporter (Chosen);

            if Candidates.is_Empty
            then
               return "";     -- And the headers need not be read more for it.
            end if;
         end if;

         for Each of Chosen
         loop
            add_Declared (Each, To => Declared, Scoped => Scoped);
         end loop;

         for Each of Ordered     -- Their packages and libraries, as XInput.h's is that of XI.h, xi.
         loop
            if is_Other (Each)
            then
               add_Names (Each, of_Chosen => False, To => other_Names);
            end if;
         end loop;

         add_Candidates (other_Names);

         if Scoped = 0     -- They gather the others.
         then
            read_Others (with_Words => True);
            Declared.union (all_Names);
         end if;

         all_Names.union (Declared);
         read_Exports;
         Best := best_Of (Declared);

         if         Best = 0     -- None of those of their names exports any of it.
           and then not is_Sought
         then
            add_Exporter (Chosen);
            read_Exports;
            Best := best_Of (Declared);
         end if;

         while Best /= 0
         loop
            declare
               Words   : constant Filenames.Vector := Compiler.Words_of (to_String (Candidates (Best).Libraries));
               Written : constant Filenames.Vector := Compiler.Words_of (to_String (Result));
            begin
               for Each of Words
               loop
                  if not Written.contains (Each)
                  then
                     append (Result, (if Result = "" then "" else " ") & Each);
                  end if;
               end loop;
            end;

            for File of Candidates (Best).Files
            loop
               Taken.include (File);
            end loop;

            if Candidates (Best).Package_Name /= ""
            then
               declare
                  Privates : constant Filenames.Vector := pkg_Config.private_Requirements (to_String (Candidates (Best).Package_Name));
               begin
                  for Each of Privates
                  loop
                     add_Package (Each);
                  end loop;
               end;
            end if;

            -- Where none more may be given, the others need not be read; but where the first were
            -- looked for in the libraries of the system (add_Exporter), as where the names of the
            -- headers lead to none of theirs, they may lead to none of those of the headers which
            -- they include: those of mbedtls3/mbedtls/x509.h are in libmbedx509, and those of
            -- bignum.h, which it includes, in libmbedcrypto.
            --
            exit when         not is_Sought
                     and then (for all Each of Candidates => (for all File of Each.Files => Taken.contains (File)));

            read_Others;
            read_Exports;

            Given.clear;

            for File of Taken
            loop
               Given.union (its_Exports (File));
            end loop;

            Wanted  .clear;
            Unserved.clear;

            for Each in its_Names.first_Index .. its_Names.last_Index
            loop
               if not (for some Name of its_Names (Each) => Given.contains (Name))
               then
                  Wanted  .union  (its_Names (Each));
                  Unserved.append (its_Files (Each));
               end if;
            end loop;

            Best := best_Of (Wanted);

            if         Best = 0
              and then is_Sought
              and then not Unserved.is_Empty
            then
               add_Exporter (Unserved);
               read_Exports;
               Best := best_Of (Wanted);
            end if;
         end loop;

         -- The headers include those of the packages whose folders are given as the library of the
         -- headers needs their libraries (find_Folders), whose inline code and version tags the
         -- wrapper refers to, as Qt's 'qt_version_tag', so it is linked with these too, but only
         -- where it is linked with that library, as it would else lack what that defines.
         --
         if Result /= ""
         then
            for Each of needed_Packages
            loop
               declare
                  Written : constant Filenames.Vector := Compiler.Words_of (to_String (Result));
               begin
                  for Word of Compiler.Words_of (pkg_Config.Libraries_of (Each))
                  loop
                     if not Written.contains (Word)
                     then
                        append (Result, " " & Word);
                     end if;
                  end loop;
               end;
            end loop;
         end if;

         return to_String (Result);
      end Libraries;


      function are_Used (Names : in Header.Name_Set) return Boolean
      is
      begin
         return (for some Each of Ordered =>        the_Headers (Each).Names       .overlap (Names)
                                            or else the_Headers (Each).tested_Names.overlap (Names));
      end are_Used;


      Text : unbounded_String;


      procedure add_Line (Line : in String := "")
      is
      begin
         append (Text, Line & LF);
      end add_Line;


      file_Limits : constant Header.Name_Set := ["CHAR_BIT",  "SCHAR_MIN", "SCHAR_MAX", "UCHAR_MAX",     -- Those which swig4ada's limits.i defines.
                                                 "SHRT_MIN",  "SHRT_MAX",  "USHRT_MAX",
                                                 "INT_MIN",   "INT_MAX",   "UINT_MAX",
                                                 "LONG_MIN",  "LONG_MAX",  "ULONG_MAX",
                                                 "LLONG_MIN", "LLONG_MAX", "ULLONG_MAX"];


      procedure add_library_Files
      --
      -- Those of swig4ada, for the types of the system and of the C++ library which the headers use.
      --
      is
         system_Types : constant Header.Name_Set := ["blkcnt_t", "clock_t", "clockid_t", "dev_t",   "gid_t",  "ino_t",
                                                     "mode_t",   "off_t",   "pid_t",     "ssize_t", "time_t", "uid_t"];

         -- Those of <sys/socket.h> which sys_socket.i declares, of swig4ada d9a1af85, without which
         -- swig4ada leaves out each typedef which is the first to name one, and what uses it:
         -- c-ares's ares_build.h has 'typedef CARES_TYPEOF_ARES_SOCKLEN_T ares_socklen_t;', of
         -- 'socklen_t', which the pointers to functions of ares.h take.
         --
         socket_Types : constant Header.Name_Set := ["sa_family_t", "socklen_t"];

         -- Those of <stdint.h> which swig4ada does not know of itself, as it knows those of a
         -- fixed width ('int32_t'), which stdint.i declares: boost's cstdint.hpp has
         -- 'boost::uint_least32_t' by 'using ::uint_least32_t;' where its platform/linux.hpp
         -- defines BOOST_HAS_STDINT_H, and its source_location's 'line ()' returns one.
         --
         integer_Types : constant Header.Name_Set := ["int_least8_t",  "int_least16_t",  "int_least32_t",  "int_least64_t",
                                                      "uint_least8_t", "uint_least16_t", "uint_least32_t", "uint_least64_t",
                                                      "int_fast8_t",   "int_fast16_t",   "int_fast32_t",   "int_fast64_t",
                                                      "uint_fast8_t",  "uint_fast16_t",  "uint_fast32_t",  "uint_fast64_t",
                                                      "intmax_t",      "uintmax_t"];

         Exceptions   : constant Header.Name_Set := ["bad_cast",     "bad_exception", "domain_error", "exception",
                                                     "invalid_argument",              "length_error", "logic_error",
                                                     "out_of_range", "overflow_error", "range_error", "runtime_error",
                                                     "underflow_error"];

         Streams      : constant Header.Name_Set := ["ios",     "iostream", "istream", "ostream", "streambuf"];
         text_Streams : constant Header.Name_Set := ["istringstream", "ostringstream", "stringbuf", "stringstream"];
         wide_Strings : constant Header.Name_Set := ["u16string", "u32string"];

         own_Files    : constant Header.Name_Set := ["string", "string_view", "wstring"];     -- Each, as do the templates, has a file of its name.
         Templates    : constant Header.Name_Set := ["complex",  "deque",    "function", "list",       "map",
                                                     "multimap", "multiset", "pair",     "set",        "shared_ptr",
                                                     "stack",    "unique_ptr",           "vector"];

         standard_Names :          Header.Name_Set;
         prior_Length   : constant Natural         := Length (Text);


         procedure add (Name : in String;   when_Needed : in Boolean)
         is
         begin
            if when_Needed
            then
               add_Line ("%include <" & Name & ".i>");
            end if;
         end add;

      begin
         for Each of Ordered
         loop
            standard_Names.union (the_Headers (Each).standard_Names);
         end loop;

         add ("file",           when_Needed => are_Used (["FILE"]));
         add ("limits",         when_Needed => are_Used (file_Limits));
         add ("sys_types",      when_Needed => are_Used (system_Types));
         add ("sys_socket",     when_Needed => are_Used (socket_Types));
         add ("stdint",         when_Needed => are_Used (integer_Types));

         add ("std_except",     when_Needed => standard_Names.overlap (Exceptions));
         add ("std_iostream",   when_Needed => standard_Names.overlap (Streams));
         add ("std_sstream",    when_Needed => standard_Names.overlap (text_Streams));
         add ("std_u16string",  when_Needed => standard_Names.overlap (wide_Strings));

         for Each of standard_Names.intersection (own_Files.union (Templates))
         loop
            add ("std_" & Each, when_Needed => True);
         end loop;

         if Length (Text) > prior_Length
         then
            add_Line;
         end if;

         if standard_Names.overlap (Templates)
         then
            add_Line ("// Each instance of a template which is wanted must be given a name, after the headers which");
            add_Line ("// declare its types. For instance: %template (int_Vector) std::vector<int>;");
            add_Line;
         end if;
      end add_library_Files;


      function Image (Options : in Filenames.Vector) return String
      is
         Result : unbounded_String;
      begin
         for Each of Options
         loop
            append (Result, Generator.to_Option (Each) & ' ');
         end loop;

         return to_String (Result);
      end Image;


      asked_Options : unbounded_String;          -- Those of which asked_Base was made,
      asked_Base    : Header.Known_Macros;       -- what answers the operators of a header by them.


      function asked_For (Includer : in String) return Header.Known_Macros
      --
      -- What answers the operators by which the condition of an include of the Includer asks the
      -- compiler what it has, as swig4ada answers them (Header.is_Likely): those of the options
      -- which decide the answers, so far, their Queries, Library, standards and '__GNUC__', and
      -- as their folders the root of the Includer and those found. leancrypto's lc_kyber.h
      -- includes each of its variants within '#if __has_include("lc_kyber_1024.h")' and the
      -- like, which the draft passed over, as it took the operator for a macro which may be
      -- defined, so that swig4ada, which sees those parts, did not know their types. Not the
      -- options whole, as to make them at each such include, and copy all they define, made
      -- boost's drafts take 0.9% longer.
      --
      is
         Key : unbounded_String := to_unbounded_String ((if as_CPP then "-c++ " else "") & to_String (the_Standard) & ' '
                                                        & (if    of_Compiler then Compiler.compiler_Options (as_CPP)
                                                           elsif of_Platform then "-platform-macros"
                                                           else                   ""));
      begin
         for Each of Modules     -- Whose own may give a standard, or '-cpp-exceptions'.
         loop
            for Word of Each.Options
            loop
               append (Key, ' ' & Word);
            end loop;
         end loop;

         if Key /= asked_Options
         then
            declare
               All_of : constant Header.Known_Macros := Module.option_Macros (to_String (Key));
            begin
               asked_Options := Key;
               asked_Base    := (CPP_Version => All_of.CPP_Version,
                                 C_Version   => All_of.C_Version,
                                 Library     => All_of.Library,
                                 Queries     => All_of.Queries,
                                 others      => <>);

               if All_of.Predefined.contains ("__GNUC__")     -- Which gcc's own operators need, and the answers of the C++ library.
               then
                  asked_Base.Predefined.insert ("__GNUC__", All_of.Predefined ("__GNUC__"));
               end if;
            end;
         end if;

         return Result : Header.Known_Macros := asked_Base
         do
            Result.Folders.include (Root_of (Includer));

            for Each of Found_Roots
            loop
               Result.Folders.include (Each);
            end loop;
         end return;
      end asked_For;


      function Options return String
      is
         the_Folders : Filenames.Vector;
         Given       : Filenames.Vector;
         Result      : unbounded_String;
      begin
         if as_CPP
         then
            append (Result, "-c++ ");
         end if;

         if the_Standard /= ""
         then
            append (Result, the_Standard & " ");
         end if;

         if of_Compiler     -- So that swig4ada sees what the headers have for gcc, which compiles the wrapper,
         then
            append (Result, Compiler.compiler_Options (as_CPP) & " ");

         elsif of_Platform     -- or at least what they test of the platform as gcc does.
         then
            append (Result, "-platform-macros ");
         end if;

         for Each of the_Features
         loop
            append (Result, Each & ' ');
         end loop;

         for Each of Ordered
         loop
            add (Root_of (Each), To => the_Folders);
         end loop;

         for Each of Found_Roots     -- As one above the root of the chosen (folder_Beyond) is that of none.
         loop
            add (Each, To => the_Folders);
         end loop;

         for Each of Modules
         loop
            add (ada.Directories.containing_Directory (to_String (Each.Filename)), To => the_Folders);

            for Folder of Each.Folders
            loop
               add (Folder, To => the_Folders);
            end loop;
         end loop;

         for Each of pkg_Folders
         loop
            add (Each, To => the_Folders);
         end loop;

         for Each of Stop_Places
         loop
            add (Each, To => the_Folders);
         end loop;

         for Each of Outside_Folders
         loop
            add (Each, To => the_Folders);
         end loop;

         for Each of the_Folders
         loop
            append (Result, Generator.to_Option ("-I" & Each) & ' ');
         end loop;

         for Each of Modules     -- A module must be read here as it is when its own binding is generated.
         loop
            declare
               Own : Filenames.Vector := Each.Options;
            begin
               if of_Platform and then Own.contains ("-platform-macros")     -- Which the draft is given already,
               then
                  Own.delete (Own.find_Index ("-platform-macros"));
               end if;

               if of_Compiler and then Own.contains ("-compiler-macros")     -- as it is this.
               then
                  Own.delete (Own.find_Index ("-compiler-macros"));
               end if;

               if not Given.contains (Image (Own))
               then
                  Given.append (Image (Own));
                  append (Result, Image (Own));
               end if;
            end;
         end loop;

         return ada.Strings.fixed.trim (to_String (Result), ada.Strings.Right);
      end Options;


      function modules_Ahead return Header.Known_Macros
      --
      -- The macros which may be defined ahead of the headers by the options and by the modules
      -- which the draft imports, as the draft's own lines are not yet known.
      --
      is
      begin
         return Result : Header.Known_Macros := Module.option_Macros (Options)
         do
            if SWIG_Erring /= ""
            then
               Result.Undefined.include ("SWIG");
            end if;

            for Each of Modules
            loop
               Result.Names.union (Header.defined_Names (text_File.load (to_String (Each.Filename))));

               for Filename of Each.Bound
               loop
                  Result.Names.union (Header.defined_Names (text_File.load (Filename)));
               end loop;

               for Filename of Each.Known
               loop
                  Result.Names.union (Header.defined_Names (text_File.load (Filename)));
               end loop;
            end loop;
         end return;
      end modules_Ahead;



      procedure choose_Features
      --
      -- A library of C may define a macro of the features of the C library, as _GNU_SOURCE,
      -- which glibc reads only where it is defined ahead of its first header, as the library's
      -- own build includes the header first: php's php_config.h, Python's pyconfig.h,
      -- glusterfs's glfs.h. The wrapper includes the C library's headers ahead of the
      -- library's, so glibc then does not declare what the library's inline functions call
      -- (php's zend_operators.h's 'memrchr'). Each which a header that the draft follows
      -- defines surely (Header.Item.sure_Values), and which may not be defined ahead already,
      -- is given in the options, with its body ('-D_GNU_SOURCE=1'), so that the compiler of
      -- the wrapper has it ahead of its first header, and swig4ada reads the headers as it
      -- does. Not in C++, as g++ defines _GNU_SOURCE itself; and only those which but add
      -- declarations, not _POSIX_C_SOURCE nor _XOPEN_SOURCE, which hide those of other
      -- standards, nor _FILE_OFFSET_BITS, which changes the size of types.
      --
      is
         Features : constant Filenames.Vector := ["_GNU_SOURCE", "_DEFAULT_SOURCE", "_BSD_SOURCE", "_LARGEFILE_SOURCE", "_LARGEFILE64_SOURCE"];
         Ahead    : constant Header.Known_Macros := modules_Ahead;
      begin
         if as_CPP
         then
            return;
         end if;

         for Name of Features
         loop
            for Each of Ordered
            loop
               declare
                  Values : Header.Definition_Map renames the_Headers (Each).sure_Values;
               begin
                  if         Values.contains (Name)
                    and then not Ahead.Names.contains (Name)
                  then
                     declare
                        Definition : constant String := Values (Name);
                        Body_First : constant Positive := Definition'First + Name'Length;
                        the_Body   : constant String   := ada.Strings.fixed.trim (Definition (Body_First .. Definition'Last), ada.Strings.Both);
                     begin
                        if ada.Strings.fixed.Index (the_Body, ada.Strings.maps.to_Set (" " & HT & '"' & ''')) = 0     -- As it is to be one word of the options.
                        then
                           the_Features.append ("-D" & Name & "=" & the_Body);
                           feature_Headers.append (ada.Directories.simple_Name (Each));
                        end if;
                     end;

                     exit;     -- The first which defines it, as the compiler comes to it first.
                  end if;
               end;
            end loop;
         end loop;
      end choose_Features;



      procedure read_Ahead (Last    : in Natural;
                            Process : not null access procedure (Filename : in String;
                                                                 Ahead    : in Header.Known_Macros))
      --
      -- Gives each of the Ordered up to the Last to the Process, with the macros which may be
      -- defined ahead of it: those ahead of the headers, those which the draft defines around it
      -- (Defines), and those which the headers before it define.
      --
      is
         Ahead   : Header.Known_Macros := ahead_of_Headers;
         Defined : Header.Definition_Map;     -- As the draft defines them around the latest headers.
      begin
         for Each in Ordered.first_Index .. Last
         loop
            declare
               the_Defines : constant Header.Definition_Map := Defines (Ordered (Each));
            begin
               if not Header.Definition_Maps."=" (the_Defines, Defined)
               then
                  for Name in Defined.iterate
                  loop
                     Ahead.Names.exclude (Header.Definition_Maps.Key (Name));
                  end loop;

                  Defined := the_Defines;

                  for Name in Defined.iterate
                  loop
                     Ahead.Names.include (Header.Definition_Maps.Key (Name));
                  end loop;
               end if;

               Process (Ordered (Each), Ahead);
               add_defined (Ordered (Each), To => Ahead.Names);

               declare
                  Included : constant Header.Name_Set := library_Names (Ordered (Each), Ahead);
               begin
                  Ahead.Names.union (Included);
               end;
            end;
         end loop;
      end read_Ahead;


      procedure add_Macros
      --
      -- Those which SWIG must take as nothing, to read the headers. Not '__attribute__', which
      -- swig4ada passes over wherever it stands, and reads for the layout of a structure, as of
      -- '__attribute__ ((packed))', which a definition of it as nothing would hide.
      --
      -- A header may use a macro which is defined by the one which includes it, and so comes
      -- after it here. Not one which it, or a header ahead of it, defines where swig4ada may see
      -- it, as protobuf's port_def.inc does PROTOBUF_EXPORT, in each part of an '#if', ahead of
      -- the headers of protobuf which use it, after which descriptor.h defines it as nothing
      -- again for SWIG: to define it ahead set off port_def.inc's '#error' where it is defined
      -- already, at which 175 of the 2,000 drafts of the sample stopped (TensorFlow's). But one
      -- which it defines only where swig4ada does not see it is: libunistring's uninorm.h
      -- includes <unistring/woe32dll.h>, which defines LIBUNISTRING_DLL_VARIABLE, within '#if 1',
      -- and defines it itself in the '#else' of that. A header which defines such a macro is
      -- read for it as swig4ada sees it, with the macros which may be defined ahead of it.
      --
      is
         Candidates   :          Header.Name_Set;     -- Those which a header defines as nothing, and one ahead of it uses,
         Defined      :          Header.Name_Set;     -- and those of them which the headers so far define where swig4ada may see it,
         used_Names   :          Header.Name_Set;     -- and the names which they use where none has defined them,
         the_Macros   :          Header.Name_Set;     -- and of the Candidates, those which one so uses.
         prior_Length : constant Natural         := Length (Text);


         procedure take (Filename : in String;   Ahead : in Header.Known_Macros)
         is
            the_Header : Header.Item renames the_Headers (Filename);
         begin
            the_Macros.union (the_Header.empty_Macros.intersection (used_Names));

            if the_Header.Macros.overlap (Candidates)
            then
               Defined.union (Header.defined_Names (Header.as_Seen (text_File.load (Filename), as_CPP, (if asks_Home (Filename, Ahead) then Header.at_Home (Ahead, Filename) else Ahead))).intersection (Candidates));
            end if;

            used_Names.union (Header.Name_Sets.difference (the_Header.Names, Defined));
         end take;


      begin
         for Each of Ordered
         loop
            Candidates.union (the_Headers (Each).empty_Macros.intersection (used_Names));
            used_Names.union (the_Headers (Each).Names);
         end loop;

         if Candidates.is_Empty
         then
            return;
         end if;

         used_Names.clear;
         read_Ahead (Ordered.last_Index, take'Access);

         for Each of the_Macros
         loop
            add_Line ("#define " & Each);
         end loop;

         if Length (Text) > prior_Length
         then
            add_Line;
         end if;
      end add_Macros;


      procedure choose_Standard
      --
      -- The least standard of the language, of those which swig4ada knows, under which it sees
      -- the fewest '#error's of the headers, each of which stops it, as a library which needs a
      -- later standard than swig4ada's own (C++98, or C90) has one: abseil's "C++ versions less
      -- than C++17 are not supported", or Python's pyatomic.h, which wants C11. It reads the
      -- headers as the draft has them, each with the macros which may be defined ahead of it,
      -- but only those which have an '#error' and name the macro of the version, as it sees as
      -- many of the others under any standard, which does not change which has the fewest: to
      -- read every header under each standard made drafting take nearly four times as long, and
      -- to count those of the others, as protobuf's '.pb.h' files, half as long again.
      --
      -- Where the headers need no later standard, it is that which the compiler of the wrapper
      -- compiles with of itself (Compiler.own_Version: C23 and C++20 of gcc 16), or the latest
      -- which swig4ada knows ahead of it, as Compile gives it none where the options have none,
      -- but where swig4ada sees more '#error's under it: else swig4ada read the headers as C90
      -- or C++98, and gcc as C23 or C++20, so that a header which chooses a type by the version
      -- of the standard has another layout to each, as php's zend_portability.h makes
      -- 'zend_max_align_t' the 'max_align_t' of C11 and else a union of its own, at whose size
      -- the wrapper's check stopped.
      --
      is
         in_CPP  : constant Boolean := as_CPP;
         Version : constant String  := (if in_CPP then "__cplusplus" else "__STDC_VERSION__");

         Known   : constant Module.Standards := Module.Standards_of (in_CPP);


         -- Of the options, and of them under each of the Known, the macros which swig4ada
         -- defines, as some differ by the standard (Module.under_Standard), each made once.
         --
         Before    : constant Header.Known_Macros := Module.option_Macros (Options);
         Under     : array (Known'Range) of Header.Known_Macros;
         has_Under : array (Known'Range) of Boolean := [others => False];


         function with_Version (Ahead : in Header.Known_Macros;   Each : in Positive) return Header.Known_Macros
         is
         begin
            if not has_Under (Each)
            then
               Under     (Each) := Module.option_Macros (Options & " " & Module.Option_of (Known (Each), in_CPP));
               has_Under (Each) := True;
            end if;

            return Module.under_Standard (Ahead, Before, Under (Each), in_CPP);
         end with_Version;


         -- A header whose '#error's may differ by the standard, with the macros which may be
         -- defined ahead of it.
         --
         type Reading is
            record
               Filename : unbounded_String;
               Ahead    : Header.Known_Macros;
            end record;

         package Reading_Vectors is new ada.Containers.Vectors (Positive, Reading);

         Varying : Reading_Vectors.Vector;


         function may_Vary (Filename : in String) return Boolean
         is (         the_Headers (Filename).has_Errors
             and then ada.Strings.fixed.Index (text_File.load (Filename), Version) /= 0);


         procedure read_Headers
         --
         -- Gathers the Varying.
         --
         is
            Last : Natural := 0;     -- The last of the Ordered which may vary, which none after it changes.


            procedure gather (Filename : in String;   Ahead : in Header.Known_Macros)
            is
            begin
               if may_Vary (Filename)
               then
                  Varying.append (Reading' (to_unbounded_String (Filename), Ahead));
               end if;
            end gather;

         begin
            for Each in Ordered.first_Index .. Ordered.last_Index
            loop
               if may_Vary (Ordered (Each))
               then
                  Last := Each;
               end if;
            end loop;

            read_Ahead (Last, gather'Access);
         end read_Headers;


         function Errors (Standard : in Positive) return Natural
         --
         -- Those of the Varying which swig4ada is sure to see under the Standard, of the Known.
         --
         is
            Result : Natural := 0;
         begin
            for Each of Varying
            loop
               Result := Result + Header.seen_Errors (text_File.load (to_String (Each.Filename)), in_CPP, (if asks_Home (to_String (Each.Filename), Each.Ahead) then Header.at_Home (with_Version (Each.Ahead, Standard), to_String (Each.Filename)) else with_Version (Each.Ahead, Standard)));
            end loop;

            return Result;
         end Errors;

         function Compilers return Positive
         --
         -- Of the Known, the latest which is not later than the compiler's own.
         --
         is
            Own    : constant Natural := Compiler.own_Version (in_CPP);
            Result : Positive         := Known'First;
         begin
            for Each in Known'Range
            loop
               if Known (Each).Version <= Own
               then
                  Result := Each;
               end if;
            end loop;

            return Result;
         end Compilers;


         procedure take (Each : in Positive)
         is
         begin
            the_Standard     := to_unbounded_String (Module.Option_of (Known (Each), in_CPP));
            ahead_of_Headers := with_Version (ahead_of_Headers, Each);
         end take;


         Own : constant Positive := Compilers;

      begin
         read_Headers;

         if Varying.is_Empty     -- As each standard has as many.
         then
            if Own /= Known'First
            then
               take (Own);
               is_Compilers := True;
            end if;

            return;
         end if;

         declare
            Least : Natural  := Errors (Known'First);
            Best  : Positive := Known'First;
         begin
            for Each in Known'First + 1 .. Known'Last
            loop
               exit when Least = 0;

               declare
                  Count : constant Natural := Errors (Each);
               begin
                  if Count < Least
                  then
                     Least := Count;
                     Best  := Each;
                  end if;
               end;
            end loop;

            if Best /= Known'First
            then
               take (Best);

            elsif     Own /= Known'First
              and then Errors (Own) <= Least
            then
               take (Own);
               is_Compilers := True;
            end if;
         end;
      end choose_Standard;


      procedure add_Layout
      --
      -- swig4ada defines no macro of a compiler, so a header which chooses a type by the size
      -- of another, or by the order of the bytes, gets the choice of another platform: X11's
      -- Xmd.h makes CARD32 an 'unsigned int' only where '__SIZEOF_LONG__' is 8, else an
      -- 'unsigned long', so that swig4ada binds it in 64 bits, and the records which use it are
      -- not laid out as gcc lays them out, which the wrapper checks. Each of gcc's macros of
      -- the data of the platform (Compiler.layout_Macros) which the headers test is defined
      -- ahead of them as gcc defines it, with those which its body names ('__BYTE_ORDER__'
      -- names '__ORDER_LITTLE_ENDIAN__'), but not one which a header defines, as one which has
      -- its own where gcc has none, nor one which may be defined ahead of them already, as by
      -- the options or as a limit of C. It comes ahead of the standard and the macros of the
      -- platform, which take these for macros which may be defined, so that an '#error' which
      -- turns on one is not one which swig4ada is sure to see, and does not count for them. Not
      -- where swig4ada is given '-platform-macros', which defines them itself.
      --
      is
         Own    : Header.Name_Set;     -- Those which the headers define,
         Tested : Header.Name_Set;     -- and those which they test.
         Chosen : Header.Name_Set;
      begin
         if of_Platform
         then
            return;
         end if;

         for Each of Ordered
         loop
            Own   .union (the_Headers (Each).Macros);
            Tested.union (the_Headers (Each).tested_Names);
         end loop;

         declare
            Layout : constant Header.Definition_Map := Compiler.layout_Macros;
            Named  :          Header.Name_Set;     -- Of the Layout, those which the headers test.
         begin
            for Each of Tested
            loop
               if Layout.contains (Each)
               then
                  Named.include (Each);
               end if;
            end loop;

            for Each of Header.with_Bodies (Named, Layout)
            loop
               if not (Own.contains (Each) or else ahead_of_Headers.Names.contains (Each))
               then
                  Chosen.include (Each);
               end if;
            end loop;

            if not Chosen.is_Empty
            then
               add_Line ("// swig4ada defines no macro of a compiler, so these of the data of the platform, which the headers");
               add_Line ("// test, are defined as gcc defines them, that their types be laid out as gcc lays them out.");

               for Each of Chosen
               loop
                  add_Line (Module.define_Line (Layout (Each)));
                  note_Defined (Each, Layout (Each));
               end loop;

               add_Line;
               ahead_of_Headers.Names.union (Chosen);
            end if;
         end;
      end add_Layout;



      procedure add_Platform
      --
      -- swig4ada defines no macro of a compiler, so a header which tells the order of the bytes
      -- by gcc's '__BYTE_ORDER__', as abseil's config.h and rapidjson.h do, or wants a system or
      -- a processor which it knows, as Qt's qprocessordetection.h and node's v8config.h do,
      -- stops it at an '#error' ("Unable to determine byte order!"). The macros of the platform
      -- (Compiler.platform_Macros) which clear such an '#error' are given it ahead of the headers,
      -- as gcc, which compiles the wrapper, defines them: of those which the header tests, the
      -- fewest under which it sees the fewest '#error's of it, with those which their bodies
      -- name, as '__BYTE_ORDER__' does '__ORDER_LITTLE_ENDIAN__', else a condition on its value
      -- would compare 0 with 0. Only a header which has an '#error' and tests one of them is
      -- read for it, under the standard which is chosen. Not where swig4ada is given
      -- '-platform-macros', which defines them itself.
      --
      is
         Platform : Header.Definition_Map;
         Names    : Header.Name_Set;     -- Those of the Platform.
         Chosen   : Header.Name_Set;


         procedure clear (Filename : in String;   Ahead : in Header.Known_Macros)
         --
         -- Chooses those which clear an '#error' of the header, where they do.
         --
         is
         begin
            if the_Headers (Filename).has_Errors
            then
               declare
                  Tested : constant Header.Name_Set := the_Headers (Filename).tested_Names.intersection (Names);     -- Of the Platform.
               begin
                  if not Tested.is_subset (Chosen)
                  then
                     Chosen.union (Header.clearing_Macros (text_File.load (Filename), as_CPP, (if asks_Home (Filename, Ahead) then Header.at_Home (Ahead, Filename) else Ahead),
                                                           Macros     => Platform,
                                                           Candidates => Tested,
                                                           Given      => Chosen));
                  end if;
               end;
            end if;
         end clear;


         Last : Natural := 0;     -- The last of the Ordered which may need them.

      begin
         if        of_Platform
           or else not (for some Each of Ordered => the_Headers (Each).has_Errors)     -- As gcc need not be asked.
         then
            return;
         end if;

         Platform := Compiler.platform_Macros;

         for Name in Platform.iterate
         loop
            Names.include (Header.Definition_Maps.Key (Name));
         end loop;

         for Each in Ordered.first_Index .. Ordered.last_Index
         loop
            if         the_Headers (Ordered (Each)).has_Errors
              and then the_Headers (Ordered (Each)).tested_Names.overlap (Names)
            then
               Last := Each;
            end if;
         end loop;

         read_Ahead (Last, clear'Access);

         if not Chosen.is_Empty
         then
            add_Line ("// swig4ada defines no macro of a compiler, so the headers would stop it at an #error without");
            add_Line ("// these of the platform, as gcc defines them.");

            for Each of Header.with_Bodies (Chosen, Platform)
            loop
               if not ahead_of_Headers.Names.contains (Each)     -- As by the layout, which leaves out one that a header defines, but not what its body names.
               then
                  add_Line (Module.define_Line (Platform (Each)));
                  note_Defined (Each, Platform (Each));
               end if;
            end loop;

            add_Line;
            ahead_of_Headers.Names.union (Header.with_Bodies (Chosen, Platform));
         end if;
      end add_Platform;



      procedure add_Folders (Filename : in String;   To : in out Filenames.Vector)
      --
      -- Adds the folders from that of the header up to its root, and the root, but for one of
      -- the system's, which has the headers of many libraries.
      --
      is
         use ada.Directories;

         Root   : constant String := Root_of (Filename, of_Chosen => True);     -- As one found for an include (folder_Above) would else narrow them for the next.
         Folder :          unbounded_String := to_unbounded_String (containing_Directory (Filename));
      begin
         while is_Within (to_String (Folder), Folder => Root)
         loop
            add (to_String (Folder), To => To);
            Folder := to_unbounded_String (containing_Directory (to_String (Folder)));
         end loop;

         if not system_Folders.contains (Root)
         then
            add (Root, To => To);
         end if;
      end add_Folders;



      function means_Other (Filename : in String;   Name : in String) return Boolean
      --
      -- Whether the header, found for an include of the Name, includes the Name itself by
      -- brackets, as it then means another header of its name, which a folder of it is not that
      -- of, as the include would come to the header, and its own include to itself: syslog-ng's
      -- compat/glib.h includes <glib.h>, which is GLib's.
      --
      is
         the_Header : constant Header.Item := (if the_Headers.contains (Filename) then the_Headers (Filename)
                                                                                 else Header.to_Header (text_File.load (Filename)));
      begin
         return (for some Each of the_Header.Includes =>         not Each.is_Quoted
                                                         and then to_String (Each.Name) = Name);
      end means_Other;



      function folder_Above (Name : in String;   Includer : in String) return String
      --
      -- The nearest of the folders from that of the Includer up to its root (add_Folders) which
      -- has the include of the Name, as curl's lib has the "curl_setup.h" of lib/vtls/vtls.h,
      -- and grpc's root the "src/core/util/json/json.h" of src/core/xds/..., which its own build
      -- gives the compiler by '-I', else "". Not one elsewhere in the tree, which may be of
      -- another library: Qt's QtTextToSpeech headers include <QString>, of QtCore, beside it in
      -- /usr/include/qt, which pkg-config gives (find_Folders), else the tree as another
      -- library's (folder_Within). Not one whose header of the Name means another (means_Other),
      -- as syslog-ng's compat/glib.h, whose folder, so made a root, had the wrapper's <string.h>
      -- find compat/string.h, which hides the C library's.
      --
      is
         Folders : Filenames.Vector;
      begin
         add_Folders (Includer, To => Folders);

         for Each of Folders
         loop
            if         is_Readable (absolute (Name, Folder => Each))
              and then not means_Other (absolute (Name, Folder => Each), Name)
            then
               return Each;
            end if;
         end loop;

         return "";
      end folder_Above;



      function folder_Beyond (Name : in String;   Includer : in String) return String
      --
      -- The nearest of the folders above the root of the Includer, up to the folder named
      -- 'include' which it is below (likely_Root), but one of the system's, which has the include
      -- of the Name, which has a folder, else "": TensorFlow's copy of pybind11 has the
      -- <pybind11/pytypes.h> of its detail/internals.h in its include folder, above the pybind11
      -- folder which its gil.h shows the root to be, by its "detail/common.h", where gcc finds
      -- the system's /usr/include/pybind11, of another version. Only where the Includer is
      -- within the first folder of the Name, there, as the header is then of the same library:
      -- not TensorFlow's copies of absl and protobuf, which /usr/include/tensorflow has, for the
      -- <absl/...> of its copy of grpc and the <google/protobuf/...> of its xla, where gcc finds
      -- the system's, as they are other libraries, protobuf's headers an '#error' to swig4ada.
      -- Not a folder below the root either, which may have a header of the name of another
      -- library's, as xmlsec's own xmlsec/openssl/evp.h is not the <openssl/evp.h> of its
      -- xmlsec/openssl/app.h, and boost hana's boost/hana/ext/boost/mpl/integral_c.hpp not the
      -- <boost/mpl/integral_c.hpp> which it includes.
      --
      -- Nor one which gcc finds in its own where the root, or a folder above it, has a folder
      -- named 'include' which has it, as a library keeps its public headers there in its tree,
      -- whose build gives it the compiler: grpc's src/core/util/sync.h, of TensorFlow's copy,
      -- includes <grpc/support/port_platform.h>, of its include folder, where gcc found the
      -- system's grpc, of another version, which the draft does not follow, so that swig4ada did
      -- not see the GPR_ABSEIL_SYNC which it defines, and read sync.h's own class of
      -- ReleasableMutexLock, where g++ read absl's, and the wrapper's check of its size failed.
      --
      is
         use ada.Directories;

         Likely : constant String  := likely_Root (Includer);
         Slash  : constant Natural := ada.Strings.fixed.Index (Name, "/");
         Folder :          unbounded_String := to_unbounded_String (Root_of (Includer, of_Chosen => True));
      begin
         if        Slash <= 1
           or else ada.Strings.fixed.Index (Name, "..") /= 0
         then
            return "";
         end if;

         while is_Within (to_String (Folder), Folder => Likely)
         loop
            declare
               Own : constant String := to_String (Folder) & "/include";
            begin
               if         not system_Folders.contains (Own)
                 and then is_Readable (absolute (Name, Folder => Own))
               then
                  return Own;
               end if;
            end;

            Folder := to_unbounded_String (containing_Directory (to_String (Folder)));

            if         not system_Folders.contains (to_String (Folder))
              and then is_Within (Includer, Folder => to_String (Folder) & '/' & Name (Name'First .. Slash - 1))
              and then is_Readable (absolute (Name, Folder => to_String (Folder)))
            then
               return to_String (Folder);
            end if;
         end loop;

         return "";
      end folder_Beyond;



      function folder_Within (Name : in String;   Includer : in String) return String
      --
      -- That of Filenames, but not one whose header of the Name means another (means_Other).
      --
      is
         Result : constant String := Filenames.folder_Within (Name, Includer, the_Tree);
      begin
         return (if Result /= "" and then means_Other (absolute (Name, Folder => Result), Name) then ""
                                                                                                else Result);
      end folder_Within;



      own_Needs  : Filenames.Vector;     -- The shared libraries which that of the chosen Headers needs,
      needs_Read : Boolean := False;     -- once they have been read.


      function Needs return Filenames.Vector
      --
      -- Those which the library of the chosen Headers needs (Exports.Needed): of those of the
      -- folders in which the linker looks, and of those which the packages give, that which
      -- exports the most of the names with their scopes which they declare (Declaration.Uses), as
      -- libKF5FileMetaData does of KF5's kfilemetadata/usermetadata.h; of as many, that whose
      -- name has the most of the numbers which the names of the Headers have, less those which
      -- they have not, as libKF6FileMetaData exports as many, and libKChart as many as libKChart6
      -- of KChart6/KChartThreeDBarAttributes.h, as a later version of a library exports the same
      -- names; then that of the shortest name. Once, and only where an include is had by several
      -- packages, as the exports of all the libraries are read for it (Exports.Exporters), 0.8 s
      -- once a session.
      --
      is
         of_Headers : Filenames.Vector;     -- The numbers of the names of the chosen Headers.


      begin
         if not needs_Read
         then
            needs_Read := True;

            declare
               use type Filenames.Vector;

               Sought : Header.Name_Set;
            begin
               for Each of Headers
               loop
                  for each_Use of Declaration.Uses (text_File.load (Each))
                  loop
                     for Name of each_Use.Names
                     loop
                        Sought.include (to_String (each_Use.Scope) & Name);
                     end loop;
                  end loop;
               end loop;

               if not Sought.is_Empty
               then
                  for Each of Headers
                  loop
                     for Number of Numbers (Each)
                     loop
                        Filenames.add (Number, To => of_Headers);
                     end loop;
                  end loop;

                  declare
                     the_Counts : constant Exports.Count_Maps.Map := Exports.Exporters (Sought, Folders => Compiler.library_Folders & pkg_Config.packaged_Libraries);
                     best_File  : unbounded_String;
                     best_Count : Natural := 0;
                     best_Fit   : Integer := 0;
                  begin
                     for Each in the_Counts.iterate
                     loop
                        declare
                           File    : constant String  := Exports.Count_Maps.Key     (Each);
                           Count   : constant Natural := Exports.Count_Maps.Element (Each);
                           its_Fit : constant Integer := number_Fit (File, of_Headers);
                        begin
                           if        Count > best_Count
                             or else (         Count = best_Count
                                      and then (        its_Fit > best_Fit
                                                or else (         its_Fit = best_Fit
                                                         and then ada.Directories.simple_Name (File)'Length < ada.Directories.simple_Name (to_String (best_File))'Length)))
                           then
                              best_File  := to_unbounded_String (File);
                              best_Count := Count;
                              best_Fit   := its_Fit;
                           end if;
                        end;
                     end loop;

                     if best_Count > 0
                     then
                        own_Needs := Exports.Needed (to_String (best_File));
                     end if;
                  end;
               end if;
            end;
         end if;

         return own_Needs;
      end Needs;


      procedure find_Folders (Rooted : out Boolean)
      --
      -- Of each include of the ordered which a compiler follows (not doubtful nor within a
      -- declaration), and finds neither beside its header (where it is quoted), nor in the
      -- folders of the options, nor in its own (Compiler.search_Folders), the folder of the
      -- library which has it (folder_Above), as a root, and whether one is Rooted, as the headers
      -- are then to be ordered again; else the folders which pkg-config gives
      -- (pkg_Config.Folders_of), as of the package of the header which has it: glibmm.h
      -- includes glib.h, of /usr/include/glib-2.0, and glibmmconfig.h, of
      -- /usr/lib/glibmm-2.68/include, without which its wrapper does not compile; else the
      -- folder of the library's tree which has it (folder_Within), as of another library which
      -- the library's own build gives the compiler, which the draft does not follow either, as
      -- one of pkg-config's. pkg-config is not asked where none is missing. One which gcc finds only in its own folders is the
      -- library's where a folder above the root of its header has it (folder_Beyond), which is
      -- then made a root too.
      --
      is
         Searched     : Filenames.Vector := Compiler.search_Folders (as_CPP);
         Asked        : Header.Name_Set;     -- Each include from a folder, which has been dealt with, as many name '<string>',
         in_Searched  : Header.Name_Set;     -- and those which are, and are not, in the Searched,
         not_Searched : Header.Name_Set;     -- as those are looked in for each but once.


         function is_Top (Folder : in String;   Includer : in String) return Boolean
         --
         -- Whether the Folder is the top of the tree of the library which the Includer is within:
         -- the first folder below one of the system's, else below likely_Root (/usr/include/php),
         -- so that a folder of its own is of the library: php's main/php.h includes "zend.h", of
         -- its Zend folder, and its Zend headers "TSRM.h", of its TSRM, as its build gives an
         -- '-I' of each, so that the draft followed main/php.h, which php_gd.h uses without
         -- including it (find_Missing), but not the Zend headers which it includes, whose macros
         -- (ZEND_EXTERN_MODULE_GLOBALS) php's main headers use, and swig4ada stopped. Not one
         -- further below, as TensorFlow's external/highwayhash, another library, which its build
         -- fetches.
         --
         is
            Above : constant String := ada.Directories.containing_Directory (Folder);
         begin
            return         is_Within (Includer, Folder => Folder)
                   and then (        Filenames.system_Folders.contains (Above)
                             or else Above = likely_Root (Includer));
         end is_Top;


         function is_Searched (Name : in String) return Boolean
         is
         begin
            if         not in_Searched .contains (Name)
              and then not not_Searched.contains (Name)
            then
               if (for some Folder of Searched => is_Readable (absolute (Name, Folder => Folder)))
               then   in_Searched .include (Name);
               else   not_Searched.include (Name);
               end if;
            end if;

            return in_Searched.contains (Name);
         end is_Searched;

      begin
         Rooted := False;

         for Each of Ordered
         loop
            add (Root_of (Each), To => Searched);
         end loop;

         for Each of Modules
         loop
            add (ada.Directories.containing_Directory (to_String (Each.Filename)), To => Searched);

            for Folder of Each.Folders
            loop
               add (Folder, To => Searched);
            end loop;
         end loop;

         for Each of Ordered
         loop
            for the_Include of the_Headers (Each).Includes
            loop
               declare
                  Name : constant String := to_String (the_Include.Name);
                  Pair : constant String := ada.Directories.containing_Directory (Each) & LF & Name;
               begin
                  if         is_Made (the_Include, Includer => Each)
                    and then not Asked.contains (Pair)
                  then
                     Asked.include (Pair);

                     if         found_Header (the_Include, Includer => Each) = ""
                       and then not (         the_Include.is_Quoted
                                     and then is_Readable (absolute (Name, Folder => ada.Directories.containing_Directory (Each))))
                     then
                        if not is_Searched (Name)
                        then
                           declare
                              Above : constant String := folder_Above (Name, Includer => Each);
                           begin
                              if Above = ""
                              then
                                 declare
                                    Of_Name  : constant Filenames.Vector := pkg_Config.Folders_of (Name, Includer => Each);
                                    Needed   : constant String           := (if         Of_Name.is_Empty     -- Where several have it, by the library which the headers' library needs.
                                                                               and then pkg_Config.is_Packaged (Name)
                                                                             then pkg_Config.Package_needed (Name, Needed => Needs)
                                                                             else "");
                                    Packaged : constant Filenames.Vector := (if Needed /= "" then pkg_Config.Folders_given (Needed)
                                                                                             else Of_Name);
                                    Within   : constant String           := (if Packaged.is_Empty then folder_Within (Name, Includer => Each)
                                                                                                   else "");
                                 begin
                                    if Needed /= ""
                                    then
                                       add (Needed, To => needed_Packages);
                                    end if;

                                    for Folder of Packaged
                                    loop
                                       if not Searched.contains (Folder)
                                       then
                                          add (Folder, To => pkg_Folders);
                                       end if;
                                    end loop;

                                    if Within = ""
                                    then
                                       null;

                                    elsif         is_Top (ada.Directories.containing_Directory (Within), Includer => Each)
                                          and then not Found_Roots.contains (Within)
                                    then
                                       Found_Roots.append (Within);
                                       Rooted := True;

                                    elsif not Found_Roots.contains (Within)
                                    then
                                       add (Within, To => pkg_Folders);
                                    end if;
                                 end;

                              elsif not Found_Roots.contains (Above)     -- As a header which found_Header does not take, as one that a module
                              then                                       -- binds, would else be found again and again.
                                 Found_Roots.append (Above);
                                 Rooted := True;
                              end if;
                           end;

                        else
                           declare
                              Beyond : constant String := folder_Beyond (Name, Includer => Each);
                           begin
                              if         Beyond /= ""
                                and then not Found_Roots.contains (Beyond)
                              then
                                 Found_Roots.append (Beyond);
                                 Rooted := True;
                              end if;
                           end;
                        end if;
                     end if;
                  end if;
               end;
            end loop;
         end loop;
      end find_Folders;



      function is_Under (Filename : in String;   Includer : in String) return Boolean
      --
      -- Whether the Includer includes the header, directly or by others which it includes, as
      -- the visits noted (Includers).
      --
      is
         Seen  : Header.Name_Set;
         Queue : Filenames.Vector := [Filename];
      begin
         while not Queue.is_Empty
         loop
            declare
               Each : constant String := Queue.last_Element;
            begin
               Queue.delete_Last;

               if Includers.contains (Each)
               then
                  for Other of Includers (Each)
                  loop
                     if Other = Includer
                     then
                        return True;
                     end if;

                     if not Seen.contains (Other)
                     then
                        Seen .insert (Other);
                        Queue.append (Other);
                     end if;
                  end loop;
               end if;
            end;
         end loop;

         return False;
      end is_Under;



      procedure order
      --
      -- Visits the headers, those which are Added first, as they are included ahead of the others,
      -- binds the chosen, and finds the folders of their includes, and so again while that finds
      -- a root of the library.
      --
      is
         function is_Known (Filename : in String) return Boolean     -- By a module which the draft imports.
         is (for some Each of Modules => Each.Bound.contains (Filename) or else Each.Known.contains (Filename));


         procedure order_Once
         is
         begin
            Outer      .clear;
            Ordered    .clear;
            Bound      .clear;
            Doubtful   .clear;
            Given      .clear;
            Scoped     .clear;
            Sure_In    .clear;
            seen_Ends  .clear;     -- As the headers are ordered anew.
            Defining_At.clear;
            Unseen_Of  .clear;
            pkg_Folders.clear;
            Visited    .clear;
            Revisited  .clear;
            Used_Under .clear;

            for Each of Added
            loop
               if is_Known (Each)
               then
                  Outer.append (Each);     -- As the compiler needs it, though the module has its types.
                  Used_Under.insert (Each, Used_Of (Each));

               elsif not Visited.contains (Each)
               then
                  Outer.append (Each);

                  declare
                     Before : constant Natural := Natural (Visited.Length);
                     Names  :          Header.Name_Set := Used_Of (Each);
                  begin
                     visit (Each);

                     for Other of Added     -- Those which it comes to, which the code then does not include, so that its comment tells their names too.
                     loop
                        if Visited.find_Index (Other) > Before
                        then
                           Names.union (Used_Of (Other));
                        end if;
                     end loop;

                     Used_Under.insert (Each, Names);
                  end;
               end if;
            end loop;

            for Each of All_Chosen
            loop
               if not Chosen.contains (Each)
               then
                  Outer.append (Each);     -- As others may need it, though it is not to be bound here.

               elsif not Visited.contains (Each)
               then
                  Outer.append (Each);
                  visit (Each);
               end if;
            end loop;

            for Each of Chosen
            loop
               bind (Each);
            end loop;
         end order_Once;


         Rooted : Boolean := True;

      begin
         while Rooted
         loop
            order_Once;
            find_Folders (Rooted);
         end loop;
      end order;



      function is_Word (Each : in Character) return Boolean
      is (ada.Characters.handling.is_Alphanumeric (Each) or else Each = '_');


      function has_Any (Text : in String;   Words : in Header.Name_Set) return Boolean
      --
      -- Whether the Text has any of the Words, in one pass, as to look for each in turn took most
      -- of the time of a draft of a header of /usr/include, whose 1,093 others are 39 MB.
      --
      is
         Starts   : array (Character) of Boolean := [others => False];     -- The first characters of the Words,
         Shortest : Positive := Positive'Last;                               -- and their lengths, as most words of the Text
         Longest  : Natural  := 0;                                           -- need not be looked up.
         First    : Natural  := 0;                                           -- Of the word being read, else 0.


         function is_Among (Last : in Positive) return Boolean     -- Whether the word from First to Last is.
         is (         Starts (Text (First))
             and then Last - First + 1 in Shortest .. Longest
             and then Words.contains (Text (First .. Last)));

      begin
         for Each of Words
         loop
            Starts (Each (Each'First)) := True;
            Shortest                   := Positive'Min (Shortest, Each'Length);
            Longest                    := Natural'Max  (Longest,  Each'Length);
         end loop;

         for Each in Text'Range
         loop
            if is_Word (Text (Each))
            then
               if First = 0
               then
                  First := Each;
               end if;

            elsif First /= 0
            then
               if is_Among (Each - 1)
               then
                  return True;
               end if;

               First := 0;
            end if;
         end loop;

         return First /= 0 and then is_Among (Text'Last);
      end has_Any;


      function unfollowed_Includes (by_Gcc_too : in Boolean := False) return Filenames.Vector
      --
      -- Those which the headers make that the draft does not follow, of the system and of other
      -- libraries, but those which are doubtful or within a declaration, by their names; and
      -- where by_Gcc_too, those which are doubtful but for whether a macro which gcc defines
      -- itself is defined (Compiler.own_Names), as gcc makes them: boost asio's detail/config.hpp
      -- includes <linux/version.h> within '#if defined (__linux__)', whose macros its conditions
      -- call (add_Calls). Not always, as they are many, as of '#ifdef __cplusplus', and made gcc
      -- take longer for the other rules, so that drafting took 2.5% longer.
      --
      is
         Result : Filenames.Vector := Outside;     -- As the draft includes them ahead of the others.


         function by_Gcc (the_Include : in Header.Include) return Boolean
         is
         begin
            return         the_Include.is_Doubtful
                   and then not the_Include.in_Declaration
                   and then the_Include.Name /= ""
                   and then (for some Name of Header.needed_Names (the_Include) => Compiler.own_Names (as_CPP).contains (Name));
         end by_Gcc;

      begin
         for Each of Ordered
         loop
            for the_Include of the_Headers (Each).Includes
            loop
               if         (is_Made (the_Include, Includer => Each) or else (by_Gcc_too and then by_Gcc (the_Include)))
                 and then found_Header (the_Include, Includer => Each) = ""
               then
                  Filenames.add (to_String (the_Include.Name), To => Result);
               end if;
            end loop;
         end loop;

         return Result;
      end unfollowed_Includes;



      Undoing     : Header.Name_Set;     -- The includes which but undefine macros, by their names where the draft does not follow them, else by their files,
      not_Undoing : Header.Name_Set;     -- and those which do more, or are not found, as each is looked for once,
      gcc_Folders : Filenames.Vector;    -- in those in which gcc looks for them, once one is.


      function is_Undone (the_Include : in Header.Include;   Includer : in String) return Boolean
      --
      -- Whether the header of the Include but undefines macros (Header.Item.is_Undoing), as upb's
      -- port/undef.inc: that which the draft finds, else that which gcc does, in the '-I' folders
      -- of the options, then in its own. One which the draft has not read is read only where its
      -- text has an 'undef', and is not kept with those which it has, as the includes of the
      -- Includer are being gone through.
      --
      is
         Name  : constant String := to_String (the_Include.Name);
         Found : constant String := found_Header (the_Include, Includer => Includer);
         Key   : constant String := (if Found = "" then Name else Found);


         procedure judge (Path : in String)
         is
            Text : constant String := text_File.load (Path);
         begin
            if         ada.Strings.fixed.Index (Text, "undef") /= 0
              and then Header.to_Header (Text).is_Undoing
            then
               not_Undoing.exclude (Key);
               Undoing    .include (Key);
            end if;
         end judge;

      begin
         if         Found /= ""
           and then the_Headers.contains (Found)
         then
            return the_Headers (Found).is_Undoing;
         end if;

         if         not Undoing    .contains (Key)
           and then not not_Undoing.contains (Key)
         then
            not_Undoing.include (Key);     -- Unless it is found to.

            if Found /= ""
            then
               judge (Found);

            else
               if gcc_Folders.is_Empty
               then
                  for Each of Compiler.Words_of (Options)
                  loop
                     if         Each'Length > 2
                       and then Each (Each'First .. Each'First + 1) = "-I"
                     then
                        gcc_Folders.append (Each (Each'First + 2 .. Each'Last));
                     end if;
                  end loop;

                  gcc_Folders.append (Compiler.search_Folders (as_CPP));
               end if;

               for Folder of gcc_Folders
               loop
                  if is_Readable (absolute (Name, Folder => Folder))
                  then
                     judge (absolute (Name, Folder => Folder));
                     exit;     -- As gcc takes the first.
                  end if;
               end loop;
            end if;
         end if;

         return Undoing.contains (Key);
      end is_Undone;



      function undoing_Includes return Filenames.Vector
      --
      -- The names of the includes which the headers make that but undefine macros, so that gcc,
      -- asked of the macros of those which the draft does not follow (Compiler.included_Macros),
      -- reads them as empty, as the draft does not follow them: each of grpc's '.upb.h' includes
      -- upb's port/def.inc ahead of its declarations, which use its UPB_INLINE, and
      -- port/undef.inc after them, as does each header of upb's which gcc reads, so it told of
      -- none of the macros of port/def.inc, however they were asked.
      --
      is
         Result : Filenames.Vector;
      begin
         for Each of Ordered
         loop
            for the_Include of the_Headers (Each).Includes
            loop
               if         is_Made   (the_Include, Includer => Each)
                 and then is_Undone (the_Include, Includer => Each)
               then
                  Filenames.add (to_String (the_Include.Name), To => Result);
               end if;
            end loop;
         end loop;

         return Result;
      end undoing_Includes;



      function library_Folders return Filenames.Vector
      --
      -- Those of each chosen header (add_Folders), the deepest first.
      --
      is
         function is_Deeper (Left, Right : in String) return Boolean
         is (Left'Length > Right'Length or else (Left'Length = Right'Length and then Left < Right));

         package by_Depth is new Filenames.Vectors.generic_Sorting ("<" => is_Deeper);

         Result : Filenames.Vector;
      begin
         for Each of Chosen
         loop
            add_Folders (Each, To => Result);
         end loop;

         by_Depth.sort (Result);
         return Result;
      end library_Folders;



      procedure find_Missing
      --
      -- A header may use the types of another of the library without including it, as its users
      -- include that first: X11's protocol headers (shmproto.h) use the CARD8 of X11/Xmd.h, its
      -- client headers (XShm.h) the Display of X11/Xlib.h, and libdrm's nouveau/nvif/*.h the
      -- __u8 of the Linux headers which libdrm/drm.h includes. So gcc stops at them, and the
      -- wrapper does not compile; nor does swig4ada know them. Where gcc tells of names which it
      -- does not know in the chosen (Compiler.unknown_Names), the headers of the folders from
      -- each up to its root (but one of the system's, which has those of many libraries, unless
      -- the chosen is in it: fann_cascade.h, of /usr/include, uses the FANN_EXTERNAL of fann.h,
      -- beside it) are looked in, and that which declares the most of them, as a type, or as a
      -- macro which it defines in any part and does not undefine (clutter-macros.h defines each
      -- of its CLUTTER_AVAILABLE_IN_* in both parts of an '#if'), is Added: XShm.h uses Display,
      -- Bool, XImage, Visual and GC, of X11/Xlib.h, rather than the Display alone of the
      -- server's X11/extensions/XKBsrv.h, beside it. Of those which declare as many, it is that
      -- which more of the headers of the folders include, as the library's own headers show
      -- where a type is to be had (Xdbe.h uses Display and Status, which both declare, and 16
      -- include X11/Xlib.h, none XKBsrv.h), else that of the nearest folder. It is kept where
      -- gcc then knows any of those names, and stops at no fatal error which it did not before,
      -- else passed over, as it may declare them only on some condition, or include what gcc
      -- does not find (php's session/php_session.h, its "php.h"). It is tried after those Added
      -- before, and ahead of them, as one of them may use its types too, and is put ahead where
      -- gcc then knows more of the names, and none which it knew before is unknown: Xaw3d's
      -- DialogP.h uses the CoreClassPart of X11/CoreP.h, which is Added, which itself uses the
      -- XtProc and the like of X11/IntrinsicP.h, which declares them ahead of including CoreP.h.
      -- So on, while gcc tells of names which another declares. The headers are then visited
      -- again, the Added first, so that the draft includes them ahead of the others, in its code
      -- and for swig4ada.
      --
      -- Those which a header of the C library declares, as gcc tells ("'uint64_t' is defined in
      -- header '<stdint.h>'", as brlapi_keycodes.h, in /usr/include, uses it without including
      -- it), are given that header, first and after each which is Added (z3_spacer.h uses the
      -- types of z3_api.h, which uses uint64_t), as one of another library (Outside), which the
      -- draft includes in its code, ahead of the others, rather than the typedef of another
      -- library, as libssh2.h's.
      --
      -- One which gcc stops in at a fatal error is tried again after another library's header is
      -- added (add_Outside), with its folders, as gcc may then find what it stopped at: CUPTI's
      -- cupti_activity.h declares the CUpti_ActivityKind which cupti_activity_deprecated.h uses,
      -- and includes <cuda.h>, whose folder only pkg-config's cuda gives, as it does for the
      -- CUaccessPolicyWindow of cuda.h, which cupti_activity_deprecated.h uses too.
      --
      -- Where neither those folders nor another library's headers (add_Outside) have any of them,
      -- the rest of the library's tree, below the outermost of the folders, is looked in too
      -- (widen): mbedtls's everest/x25519.h uses the mbedtls_ecp_keypair of mbedtls/ecp.h, of
      -- /usr/include/mbedtls3, its root, and bullet's SoftDemo/TorusMesh.h the btScalar of
      -- LinearMath/btScalar.h, so that the draft is of C++.
      --
      -- Only a draft of C is looked over, as g++ takes some 0.6 s a draft of C++, which would
      -- nearly double drafting, where gcc takes 0.014 s a draft of C.
      --
      is
         package Folder_Maps is new ada.Containers.indefinite_ordered_Maps (String, Filenames.Vector, "=" => Filenames.Vectors."=");
         package Count_Maps  is new ada.Containers.indefinite_ordered_Maps (String, Positive);

         most_Asks : constant := 8;     -- Of gcc, as each header which is tried asks again.

         First_Outer : constant Filenames.Vector := Outer;

         Unknown  : Header.Name_Set;
         Stops    : Header.Name_Set;       -- Where gcc stops, at a fatal error, as at an include which it does not find.
         Folders  : Filenames.Vector;      -- Those to look in, the nearest first,
         Listed   : Folder_Maps.Map;       -- and the headers in each.
         Tried    : Filenames.Vector;
         Stopped  : Filenames.Vector;      -- Of the Tried, those which gcc stopped in at a fatal error, as at an include which it does not find.
         Declares : Name_Set_Maps.Map;     -- Of each header which has been read for them, the types and macros which it declares,
         Lacking  : Name_Set_Maps.Map;     -- and of each which has none of them as a word, those, as it is not read again for them.
         Included : Count_Maps.Map;        -- Of each name which the headers of the Folders include, as it is written, how many do,
         Counted  : Boolean := False;      -- once they have been counted.


         function unknown_Names (Asked    : in     Filenames.Vector;
                                 Stops    :    out Header.Name_Set;
                                 Standard :    out Header.Definition_Map) return Header.Name_Set
         --
         -- Those which gcc does not know in the Asked, with the Options (Compiler.unknown_Names).
         -- Where it stops at an include which it does not find, as one of a header which the draft
         -- does not order, the folder of the library's tree which has it (folder_Within, from the
         -- first chosen) is given too (Stop_Places), as the library's own build gives it the
         -- compiler, and gcc is asked again, for at most 10 such: php's main/php.h, whose
         -- PHP_MINIT_FUNCTION php_pdo.h uses without including it, includes zend_virtual_cwd.h,
         -- which includes "TSRM.h", of php's TSRM folder, which no header of the draft includes,
         -- so that gcc stopped at it, and main/php.h was passed over. Else the folders which
         -- pkg-config gives of it (pkg_Config.Folders_of), as find_Folders gives those of an include
         -- of the ordered: syslog-ng's control/control-server-unix.h uses the ControlServer of
         -- control/control.h without including it, which includes syslog-ng.h, which includes
         -- compat/glib.h, which includes GLib's <glib.h>, at which gcc stopped, as no header of
         -- the draft but control-server-unix.h, which includes nothing, gave GLib's folders.
         --
         is
            Missing : constant String := ": No such file or directory";
         begin
            for Round in 1 .. 10
            loop
               declare
                  Result : constant Header.Name_Set := Compiler.unknown_Names (Asked, Options, Stops, Standard);
                  Found  :          Boolean         := False;
               begin
                  for Each of Stops
                  loop
                     declare
                        Last : constant Natural := ada.Strings.fixed.Index (Each, Missing);
                     begin
                        if         Last > Each'First
                          and then not First_Outer.is_Empty
                        then
                           declare
                              Name   : constant String           := Each (Each'First .. Last - 1);
                              Folder : constant String           := folder_Within (Name, Includer => First_Outer.first_Element);
                              Places : constant Filenames.Vector := (if Folder /= "" then Filenames.Vector'[Folder]     -- Qualified for GNAT 15.
                                                                                     else pkg_Config.Folders_of (Name, Includer => First_Outer.first_Element));
                           begin
                              for Place of Places
                              loop
                                 if         not Stop_Places.contains (Place)
                                   and then not pkg_Folders.contains (Place)
                                 then
                                    Stop_Places.append (Place);
                                    Found := True;
                                 end if;
                              end loop;
                           end;
                        end if;
                     end;
                  end loop;

                  if         not Found
                    or else Round = 10
                  then
                     return Result;
                  end if;
               end;
            end loop;

            return Header.Name_Sets.empty_Set;     -- Not reached.
         end unknown_Names;


         function unknown_Names (Asked : in     Filenames.Vector;
                                 Stops :    out Header.Name_Set) return Header.Name_Set
         is
            Standard : Header.Definition_Map;
         begin
            return unknown_Names (Asked, Stops, Standard);
         end unknown_Names;


         function Declared (Filename : in String) return Header.Name_Set
         --
         -- Of the Unknown, those which the header declares, as a type, or as a macro which it
         -- defines and does not undefine. It is read only where it has any of them as a word.
         --
         is
         begin
            if not Declares.contains (Filename)
            then
               if         Lacking.contains (Filename)
                 and then Unknown.is_Subset (of_Set => Lacking (Filename))
               then
                  return Header.Name_Sets.empty_Set;
               end if;

               declare
                  Text  : constant String := text_File.load (Filename);
                  Names : Header.Name_Set;
               begin
                  if not has_Any (Text, Unknown)
                  then
                     Lacking.include (Filename, Unknown);     -- And it is read again for those which are Unknown later.
                     return Header.Name_Sets.empty_Set;
                  end if;

                  for Each of Declaration.Names (Text)
                  loop
                     Names.include (to_String (Each.Name));
                  end loop;

                  load (Filename);
                  Names.union (Header.Name_Sets.difference (the_Headers (Filename).Macros,     -- In any part, as gcc tells whether it then knows them: clutter's
                                                            the_Headers (Filename).undone_Macros));     -- clutter-macros.h defines each of its CLUTTER_AVAILABLE_IN_*
                                                                                                        -- in both parts of an '#if'. Not those which it
                                                                                                        -- undefines, as X11's randrproto.h does its Atom.
                  Declares.insert (Filename, Names);
               end;
            end if;

            return Header.Name_Sets.intersection (Declares (Filename), Unknown);
         end Declared;


         function Listing (Folder : in String) return Filenames.Vector
         --
         -- The headers of the Folder, by their names.
         --
         is
            use ada.Directories;

            the_Search : Search_Type;
            the_Entry  : Directory_Entry_Type;
         begin
            if not Listed.contains (Folder)
            then
               declare
                  Result : Filenames.Vector;
               begin
                  start_Search (the_Search, Folder, "*.h", [Ordinary_File => True, others => False]);

                  while more_Entries (the_Search)
                  loop
                     get_next_Entry (the_Search, the_Entry);
                     Result.append (Folder & "/" & simple_Name (the_Entry));
                  end loop;

                  end_Search (the_Search);
                  Sorting.sort (Result);
                  Listed.insert (Folder, Result);

               exception
                  when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                     Listed.insert (Folder, Filenames.Vectors.empty_Vector);
               end;
            end if;

            return Listed (Folder);
         end Listing;


         function Headers_in (Folder : in String) return Filenames.Vector
         --
         -- Those of its which have not been tried, nor are chosen; but one which is ordered may be,
         -- as it may come after the chosen which uses its types: X11's ImUtil.h uses Display,
         -- of X11/Xlib.h, which XKBlib.h, chosen after it, includes.
         --
         is
         begin
            return Result : Filenames.Vector
            do
               for Each of Listing (Folder)
               loop
                  if not (Tried.contains (Each) or else All_Chosen.contains (Each))
                  then
                     Result.append (Each);
                  end if;
               end loop;
            end return;
         end Headers_in;


         function Includers_of (Filename : in String) return Natural
         --
         -- How many of the headers of the Folders include the header, as its name ends with what
         -- they include ('X11/Xlib.h', or 'Xlib.h' beside it). They are counted the first time.
         --
         is
            Result : Natural := 0;
         begin
            if not Counted
            then
               Counted := True;

               for Folder of Folders
               loop
                  for Each of Listing (Folder)
                  loop
                     declare
                        use ada.Strings.fixed;

                        Word  : constant String := "include";
                        Text  : constant String := text_File.load (Each);
                        First :          Natural := Index (Text, Word);
                     begin
                        while First /= 0
                        loop
                           declare
                              Hash : constant Natural := Index_non_Blank (Text (Text'First .. First - 1), Going => ada.Strings.Backward);
                              Name : constant Natural := Index_non_Blank (Text, From => First + Word'Length);
                              Last :          Natural;
                           begin
                              if         Hash /= 0 and then Text (Hash) = '#'
                                and then Name /= 0 and then Text (Name) in '<' | '"'
                              then
                                 Last := Index (Text, (if Text (Name) = '<' then ">" else """"), From => Name + 1);

                                 if Last > Name + 1
                                 then
                                    declare
                                       the_Name : constant String := Text (Name + 1 .. Last - 1);
                                    begin
                                       if Included.contains (the_Name)
                                       then   Included.replace (the_Name, Included (the_Name) + 1);
                                       else   Included.insert  (the_Name, 1);
                                       end if;
                                    end;
                                 end if;
                              end if;
                           end;

                           First := Index (Text, Word, From => First + Word'Length);
                        end loop;
                     end;
                  end loop;
               end loop;
            end if;

            for Each in Included.iterate
            loop
               declare
                  Name : constant String := Count_Maps.Key (Each);
               begin
                  if         Filename'Length > Name'Length
                    and then Filename (Filename'Last - Name'Length .. Filename'Last) = '/' & Name
                  then
                     Result := Result + Count_Maps.Element (Each);
                  end if;
               end;
            end loop;

            return Result;
         end Includers_of;


         function best_Header return String
         --
         -- That which declares the most of the Unknown, else, of those which declare as many, that
         -- which the most of the headers of the Folders include, else that of the nearest folder,
         -- else "".
         --
         is
            Best : unbounded_String;
            Most : Natural := 0;
         begin
            for Folder of Folders
            loop
               for Each of Headers_in (Folder)
               loop
                  declare
                     Count : constant Natural := Natural (Declared (Each).Length);
                  begin
                     if        Count > Most
                       or else (         Count > 0
                                and then Count = Most
                                and then Includers_of (Each) > Includers_of (to_String (Best)))
                     then
                        Best := to_unbounded_String (Each);
                        Most := Count;
                     end if;
                  end;
               end loop;
            end loop;

            return to_String (Best);
         end best_Header;


         type Candidate is
            record
               Name     : unbounded_String;     -- As the include writes it, 'gtk/gtk.h',
               Filename : unbounded_String;     -- the header which gcc finds,
               Folders  : Filenames.Vector;     -- and the folders which it is to be given for it.
            end record;

         package Candidate_Vectors is new ada.Containers.Vectors (Positive, Candidate);
         package Text_Maps         is new ada.Containers.indefinite_ordered_Maps (String, String);

         most_Tree : constant := 4_000;     -- Of the headers which are looked through for the Candidates, as more are of many libraries.

         Candidates    : Candidate_Vectors.Vector;
         are_Gathered  : Boolean := False;
         Dropped       : Filenames.Vector;     -- Of the Candidates, by their names, those after which gcc knew none of the Unknown.
         Outside_Files : Filenames.Vector;     -- Of the Outside, the headers which gcc finds, in turn.


         procedure take_Standard (Standard : in Header.Definition_Map)
         --
         -- Gives the draft each header of the C library which gcc tells declares a name that it does
         -- not know ("'uint64_t' is defined in header '<stdint.h>'"), as one of another library
         -- (Outside), ahead of the others, rather than a library's own of the name.
         --
         is
         begin
            for Each in Standard.iterate
            loop
               declare
                  Name : constant String := Header.Definition_Maps.Key     (Each);
                  File : constant String := Header.Definition_Maps.Element (Each);
               begin
                  if not Outside_Used.contains (File)
                  then
                     Outside      .append (File);
                     Outside_Files.append (File);     -- As gcc finds it where it looks for those between '<' and '>', though it is quoted.
                     Outside_Used .insert (File, Header.Name_Sets.empty_Set);
                  end if;

                  Outside_Used (File).include (Name);
               end;
            end loop;
         end take_Standard;


         procedure gather_Candidates
         --
         -- The includes of other libraries' headers which the headers of the library that include
         -- the chosen make, directly or by others of the library, the nearest first, and then those
         -- of the headers of the library which they include, as a compiler reads those too, ahead
         -- of the chosen: libgimp/gimpui.h includes <gtk/gtk.h>, and gimp.h, which includes
         -- <gegl.h>, ahead of libgimpwidgets/gimpwidgets.h, which includes gimpcolorselection.h,
         -- which uses gegl's GeglColor. The headers are those of the tree below the outermost of
         -- the Folders, of at most most_Tree headers. Each is found in gcc's own folders, else in
         -- those which pkg-config gives of the package of the header which includes it
         -- (pkg_Config.Folders_of). Not one which the ordered make already, as gcc reads it
         -- already, nor one which is doubtful or within a declaration.
         --
         is
            use ada.Directories;

            Searched   : constant Filenames.Vector := Compiler.search_Folders (as_CPP);
            Made       : constant Filenames.Vector := unfollowed_Includes;
            Tree       :          Filenames.Vector;
            is_Too_Big :          Boolean := False;
            Texts      :          Text_Maps.Map;        -- Of the Tree, as each is looked through more than once.
            Reached    :          Filenames.Vector;     -- The chosen, and the headers which include them, the nearest first (not the Added, as most of X11's include its Xlib.h),
            Latest     :          Filenames.Vector;     -- and those of these which were reached last,
            Read       :          Filenames.Vector;     -- and the headers of the library which those include, in turn.


            procedure list (Folder : in String;   Depth : in Positive := 1)
            is
               most_Depth : constant := 12;     -- As a link to a folder above would else be followed for ever.

               the_Search : Search_Type;
               the_Entry  : Directory_Entry_Type;
               Headers    : Filenames.Vector;     -- Of the Folder, in the order of their names, as the first of as many is taken,
               Inner      : Filenames.Vector;     -- and the folders in it.
            begin
               start_Search (the_Search, Folder, "", [Ordinary_File | Directory => True, others => False]);

               while more_Entries (the_Search)
               loop
                  get_next_Entry (the_Search, the_Entry);

                  declare
                     Name : constant String := simple_Name (the_Entry);
                  begin
                     if    kind (the_Entry) = Directory
                     then
                        if Name /= "." and then Name /= ".."
                        then
                           Inner.append (Folder & "/" & Name);
                        end if;

                     elsif         Name'Length > 2
                           and then Name (Name'Last - 1 .. Name'Last) = ".h"
                     then
                        Headers.append (Folder & "/" & Name);
                     end if;
                  end;

                  is_Too_Big := Natural (Tree.Length) + Natural (Headers.Length) > most_Tree;
                  exit when is_Too_Big;
               end loop;

               end_Search (the_Search);
               Sorting.sort (Headers);
               Sorting.sort (Inner);
               Tree.append (Headers);

               for Each of Inner
               loop
                  exit when is_Too_Big or else Depth = most_Depth;
                  list (Each, Depth + 1);
               end loop;

            exception
               when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                  null;
            end list;


            procedure consider (Name : in String;   Includer : in String)
            --
            -- Adds the include of the Name, of another library's header, which the Includer makes.
            --
            is
               Packaged : Filenames.Vector;
            begin
               if        Made.contains (Name)
                 or else (for some Each of Candidates => Each.Name = Name)
               then
                  return;
               end if;

               for Folder of Searched
               loop
                  if is_Readable (absolute (Name, Folder => Folder))
                  then
                     Candidates.append (Candidate'(to_unbounded_String (Name),
                                                   to_unbounded_String (absolute (Name, Folder => Folder)),
                                                   Filenames.Vectors.empty_Vector));
                     return;
                  end if;
               end loop;

               Packaged := pkg_Config.Folders_of (Name, Includer => Includer);

               for Folder of Packaged
               loop
                  if is_Readable (absolute (Name, Folder => Folder))
                  then
                     Candidates.append (Candidate'(to_unbounded_String (Name),
                                                   to_unbounded_String (absolute (Name, Folder => Folder)),
                                                   Packaged));
                     return;
                  end if;
               end loop;
            end consider;

         begin
            for Each of Folders
            loop
               if not (for some Other of Folders => Other /= Each and then is_Within (Each, Folder => Other))
               then
                  list (Each);
               end if;
            end loop;

            if is_Too_Big
            then
               return;
            end if;

            Latest.append (Chosen);
            Reached.append (Latest);

            for Each of Tree
            loop
               Texts.insert (Each, text_File.load (Each));
            end loop;

            while not Latest.is_Empty
            loop
               declare
                  Names : Filenames.Vector;     -- Of the Latest, as an include would end.
               begin
                  for Each of Latest
                  loop
                     Names.append (simple_Name (Each));
                  end loop;

                  Latest.clear;

                  for Each of Tree
                  loop
                     if not Reached.contains (Each)
                     then
                        declare
                           Text : String renames Texts (Each);
                        begin
                           if (for some Name of Names => ada.Strings.fixed.Index (Text, Name) /= 0)
                           then
                              load (Each);

                              if (for some the_Include of the_Headers (Each).Includes
                                  => Reached.contains (found_Header (the_Include, Includer => Each)))
                              then
                                 Latest.append (Each);
                              end if;
                           end if;
                        end;
                     end if;
                  end loop;

                  Reached.append (Latest);
               end;
            end loop;

            for Each of Reached
            loop
               if not Chosen.contains (Each)
               then
                  Read.append (Each);
               end if;
            end loop;

            declare
               Next : Positive := 1;
            begin
               while Next <= Natural (Read.Length)
               loop
                  declare
                     Includer : constant String := Read (Next);
                     Includes : constant Header.Include_Vector := the_Headers (Includer).Includes;     -- As 'load' adds to the_Headers.
                  begin
                     for the_Include of Includes
                     loop
                        if not (the_Include.is_Doubtful or else the_Include.in_Declaration)
                        then
                           declare
                              Found : constant String := found_Header (the_Include, Includer => Includer);
                           begin
                              if Found = ""
                              then
                                 if the_Include.Name /= ""     -- As of a computed include, whose header is not known.
                                 then
                                    consider (to_String (the_Include.Name), Includer => Includer);
                                 end if;

                              elsif not (Read.contains (Found) or else Reached.contains (Found))
                              then
                                 load (Found);
                                 Read.append (Found);
                              end if;
                           end;
                        end if;
                     end loop;
                  end;

                  Next := Next + 1;
               end loop;
            end;
         end gather_Candidates;


         function add_Outside return Boolean
         --
         -- Adds to the Outside that of the Candidates after which gcc knows any of the Unknown,
         -- and stops at no fatal error which it did not before, which leaves the fewest names that
         -- it does not know, and of those which leave as many, that after which it knows the most
         -- of the Unknown, and tells whether one is. Not the most alone, as one may let gcc see a
         -- use of what another declares: GLib's G_DECLARE_FINAL_TYPE, of <gio/gio.h>, declares a
         -- structure whose member is of GtkTextViewClass, which <gtk/gtk.h> declares, after GLib.
         --
         is
            Best       : Natural := 0;
            Most       : Natural := 0;
            Fewest     : Natural := Natural'Last;
            Best_Left  : Header.Name_Set;
            Best_Stops : Header.Name_Set;
         begin
            if not are_Gathered
            then
               gather_Candidates;
               are_Gathered := True;

               if Candidates.is_Empty
               then
                  return False;
               end if;

               declare
                  Asked     : Filenames.Vector := Outside_Files;     -- All of them, as where gcc then knows none, none is tried alone.
                  Given     : unbounded_String := to_unbounded_String (Options);
                  new_Stops : Header.Name_Set;
               begin
                  for Each of Candidates
                  loop
                     Asked.append (to_String (Each.Filename));

                     for Folder of Each.Folders
                     loop
                        append (Given, ' ' & Generator.to_Option ("-I" & Folder));
                     end loop;
                  end loop;

                  Asked.append (Added);
                  Asked.append (First_Outer);

                  declare
                     Left : constant Header.Name_Set := Compiler.unknown_Names (Asked, to_String (Given), new_Stops);
                  begin
                     if         new_Stops.is_Subset (of_Set => Stops)
                       and then Header.Name_Sets.difference (Unknown, Left).is_Empty
                     then
                        Candidates.clear;
                        return False;
                     end if;
                  end;
               end;
            end if;

            for Each in Candidates.first_Index .. Candidates.last_Index
            loop
               declare
                  the_Candidate : constant Candidate := Candidates (Each);
               begin
                  if not (        Outside.contains (to_String (the_Candidate.Name))
                          or else Dropped.contains (to_String (the_Candidate.Name)))
                  then
                     declare
                        Asked     : Filenames.Vector := Outside_Files;     -- Each after those whose types it uses.
                        Given     : unbounded_String := to_unbounded_String (Options);
                        new_Stops : Header.Name_Set;
                     begin
                        Asked.append (to_String (the_Candidate.Filename));
                        Asked.append (Added);
                        Asked.append (First_Outer);

                        for Folder of the_Candidate.Folders
                        loop
                           append (Given, ' ' & Generator.to_Option ("-I" & Folder));
                        end loop;

                        declare
                           Left  : constant Header.Name_Set := Compiler.unknown_Names (Asked, to_String (Given), new_Stops);
                           Known : constant Natural         := Natural (Header.Name_Sets.difference (Unknown, Left).Length);
                        begin
                           if Known = 0
                           then
                              Dropped.append (to_String (the_Candidate.Name));     -- As it would know none later either, but where another lets gcc see more.
                           end if;

                           if         Known > 0
                             and then new_Stops.is_Subset (of_Set => Stops)
                             and then (        Natural (Left.Length) < Fewest
                                       or else (Natural (Left.Length) = Fewest and then Known > Most))
                           then
                              Best       := Each;
                              Most       := Known;
                              Fewest     := Natural (Left.Length);
                              Best_Left  := Left;
                              Best_Stops := new_Stops;
                           end if;
                        end;
                     end;
                  end if;
               end;
            end loop;

            if Best = 0
            then
               return False;
            end if;

            declare
               the_Candidate : constant Candidate := Candidates (Best);
               Name          : constant String    := to_String (the_Candidate.Name);
            begin
               Outside      .append (Name);
               Outside_Files.append (to_String (the_Candidate.Filename));
               Outside_Used .insert (Name, Header.Name_Sets.difference (Unknown, Best_Left));

               for Folder of the_Candidate.Folders
               loop
                  add (Folder, To => Outside_Folders);
               end loop;

               Unknown := Best_Left;
               Stops   := Best_Stops;
            end;

            return True;
         end add_Outside;


         is_Widened : Boolean := False;

         procedure widen
         --
         -- Adds to the Folders the others of the library's tree, below the outermost of them, as
         -- a header may use the types of one in another folder of it: mbedtls's everest/x25519.h
         -- uses the mbedtls_ecp_keypair of mbedtls/ecp.h, of /usr/include/mbedtls3, its root. Not
         -- where the tree has more than most_Tree headers, as of many libraries.
         --
         is
            use ada.Directories;

            Inner      : Filenames.Vector;     -- The folders of the tree, below the outermost.
            Count      : Natural := 0;         -- The headers in them.
            is_Too_Big : Boolean := False;


            procedure list (Folder : in String;   Depth : in Positive := 1)
            is
               most_Depth : constant := 12;     -- As a link to a folder above would else be followed for ever.

               the_Search : Search_Type;
               the_Entry  : Directory_Entry_Type;
               Below      : Filenames.Vector;
            begin
               start_Search (the_Search, Folder, "", [Directory => True, others => False]);

               while more_Entries (the_Search)
               loop
                  get_next_Entry (the_Search, the_Entry);

                  declare
                     Name : constant String := simple_Name (the_Entry);
                  begin
                     if Name /= "." and then Name /= ".."
                     then
                        Below.append (Folder & "/" & Name);
                     end if;
                  end;
               end loop;

               end_Search (the_Search);
               Sorting.sort (Below);

               for Each of Below
               loop
                  Count      := Count + Natural (Listing (Each).Length);
                  is_Too_Big := Count > most_Tree;
                  exit when is_Too_Big;

                  Inner.append (Each);

                  if Depth < most_Depth
                  then
                     list (Each, Depth + 1);
                  end if;

                  exit when is_Too_Big;
               end loop;

            exception
               when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                  null;
            end list;

         begin
            is_Widened := True;

            for Each of Folders
            loop
               if not (for some Other of Folders => Other /= Each and then Filenames.is_Within (Each, Folder => Other))
               then
                  list (Each);
               end if;

               exit when is_Too_Big;
            end loop;

            if not is_Too_Big
            then
               for Each of Inner
               loop
                  if not Folders.contains (Each)
                  then
                     Folders.append (Each);
                  end if;
               end loop;

               Counted := False;     -- As the headers which include each are to be counted in them too.
               Included.clear;
            end if;
         end widen;


         Refused : Header.Name_Set;     -- The moves which gcc did not bear out (moved_After), as 'Later|Ahead'.


         function moved_After return Boolean
         --
         -- Moves the first of the Added which one after it includes, directly or by others, as the
         -- headers were visited, but not where it includes that one too, to just after that one,
         -- where gcc then knows as many of the names, and stops at no fatal error which it did not
         -- before, and tells whether it did, as the code then includes that one alone, and the
         -- other is read where that one includes it: mbedtls's psa/crypto_extra.h uses the
         -- psa_driver_pake_context_t of psa/crypto_driver_contexts_composites.h, and the
         -- psa_key_derivation_operation_t of psa/crypto.h, which includes that by crypto_struct.h,
         -- after the structures which it uses, so that, ahead of psa/crypto.h, gcc met
         -- 'struct psa_hash_operation_s' incomplete, and the wrapper's check of the layout of
         -- mbedtls_psa_hmac_operation_t failed. Not php's ext/session/php_session.h, which comes to
         -- main/php.h only after ext/standard/php_filestat.h, which uses its PHP_RINIT_FUNCTION
         -- without including it. It is the other which is moved, so that those between them keep
         -- their places: X11's lbxproto.h uses X11/Xmd.h, X11/X.h and X11/Xproto.h, which includes
         -- Xmd.h, and defines Window, KeyCode and the like as macros, which it undefines at its
         -- end, and to put it ahead of X.h made swig4ada take X.h's typedefs of them for
         -- redefinitions, and leave them out.
         --
         is
         begin
            for Ahead in Added.first_Index .. Added.last_Index
            loop
               for Later in Ahead + 1 .. Added.last_Index
               loop
                  if         is_Under (Added (Ahead), Includer => Added (Later))
                    and then not is_Under (Added (Later), Includer => Added (Ahead))
                    and then not Refused.contains (Added (Later) & "|" & Added (Ahead))
                  then
                     declare
                        Moved     : Filenames.Vector := Added;
                        Asked     : Filenames.Vector := Outside_Files;
                        new_Stops : Header.Name_Set;
                     begin
                        Moved.insert (Later + 1, Added (Ahead));
                        Moved.delete (Ahead);

                        Asked.append (Moved);
                        Asked.append (First_Outer);

                        if         unknown_Names (Asked, new_Stops).is_Subset (of_Set => Unknown)
                          and then new_Stops.is_Subset (of_Set => Stops)
                        then
                           Added := Moved;
                           return True;
                        end if;

                        Refused.insert (Added (Later) & "|" & Added (Ahead));
                     end;
                  end if;
               end loop;
            end loop;

            return False;
         end moved_After;

      begin
         if is_CPP
         then
            return;
         end if;

         declare
            Standard : Header.Definition_Map;
         begin
            Unknown := unknown_Names (First_Outer, Stops, Standard);

            if not Standard.is_Empty     -- Those of a header of the C library, which gcc tells of, as brlapi_keycodes.h uses <stdint.h>'s 'uint64_t'.
            then
               take_Standard (Standard);

               declare
                  Asked : Filenames.Vector := Outside_Files;
               begin
                  Asked.append (First_Outer);
                  Unknown := unknown_Names (Asked, Stops);
               end;
            end if;
         end;

         if Unknown.is_Empty
         then
            return;
         end if;

         Folders := library_Folders;

         for Each of Chosen     -- One of a system's folder itself, as fann_cascade.h of /usr/include, which uses the FANN_EXTERNAL of fann.h, beside it.
         loop
            declare
               Folder : constant String := ada.Directories.containing_Directory (Each);
            begin
               if         Filenames.system_Folders.contains (Folder)
                 and then not Folders.contains (Folder)
               then
                  Folders.append (Folder);
               end if;
            end;
         end loop;

         for Ask in 2 .. most_Asks
         loop
            declare
               Best : constant String := best_Header;
            begin
               if Best = ""
               then
                  if add_Outside
                  then
                     for Each of Stopped     -- To be tried again, as gcc may now find what it stopped at in them: CUPTI's cupti_activity.h,
                     loop                    -- which declares the CUpti_ActivityKind of cupti_activity_deprecated.h, includes <cuda.h>, whose
                        Tried.delete (Tried.find_Index (Each));     -- folder only pkg-config's cuda gives.
                     end loop;

                     Stopped.clear;

                  else                       -- Where none of the library's declares any of them, nor another library's.
                     exit when is_Widened;
                     widen;                  -- So those of the rest of the tree are looked in.
                  end if;
               else
                  Tried.append (Best);

                  declare
                     type Place is (After, Ahead);     -- Of the Added, as one of them may use its types too.

                     Used      : array (Place) of Header.Name_Set;     -- Of those which it declares, those which gcc then knows,
                     Left      : array (Place) of Header.Name_Set;     -- and those which it does not.
                     new_Stops : array (Place) of Header.Name_Set;
                     Standards : array (Place) of Header.Definition_Map;
                     Taken     : Place;
                  begin
                     for Each in Place
                     loop
                        exit when Each = Ahead and then Added.is_Empty;     -- As ahead of none is after them.

                        declare
                           Asked : Filenames.Vector := Outside_Files;     -- The headers which gcc is given, each after those whose types it uses.
                        begin
                           if Each = Ahead
                           then
                              Asked.append (Best);
                              Asked.append (Added);
                           else
                              Asked.append (Added);
                              Asked.append (Best);
                           end if;

                           Asked.append (First_Outer);

                           Left (Each) := unknown_Names (Asked, new_Stops (Each), Standards (Each));
                           Used (Each) := Declared (Best);

                           if         new_Stops (Each).is_Subset (of_Set => Stops)
                             and then (Each = After or else Left (Each).is_Subset (of_Set => Unknown))     -- Ahead, it may itself use the types of the Added.
                           then
                              Used (Each).difference (Left (Each));
                           else
                              Used (Each).clear;     -- As gcc stops in it, so tells of nothing after.
                           end if;
                        end;
                     end loop;

                     Taken := (if         not Used (Ahead).is_Empty
                                 and then (Used (After).is_Empty or else Natural (Left (Ahead).Length) < Natural (Left (After).Length))
                               then Ahead
                               else After);

                     if         Used (Taken).is_Empty
                       and then not new_Stops (After).is_Subset (of_Set => Stops)
                     then
                        Stopped.append (Best);
                     end if;

                     if not Used (Taken).is_Empty
                     then
                        if Taken = Ahead
                        then   Added.prepend (Best);
                        else   Added.append  (Best);
                        end if;

                        Used_Of.insert (Best, Used (Taken));
                        Unknown := Left      (Taken);
                        Stops   := new_Stops (Taken);

                        take_Standard (Standards (Taken));     -- As z3_api.h, which z3_spacer.h uses the types of, uses <stdint.h>'s uint64_t.

                        for Each in Standards (Taken).iterate
                        loop
                           Unknown.exclude (Header.Definition_Maps.Key (Each));
                        end loop;
                     end if;
                  end;
               end if;
            end;

            exit when Unknown.is_Empty;
         end loop;

         if not Added.is_Empty
         then
            order;

            for Round in 1 .. 10     -- As each move but puts an includer ahead of what it includes.
            loop
               exit when not moved_After;
               order;
            end loop;
         end if;
      end find_Missing;



      procedure find_Includers
      --
      -- A header of C++ may include nothing, as it uses what the header which includes it
      -- includes or declares ahead of it, which its users include in its place: each of HDF5's
      -- C++ headers (H5IntType.h) uses the H5CPP_DLL of H5api_adpt.h and the classes of the others
      -- (AtomType, PredType), which H5Cpp.h includes ahead of it, so that g++ stops at it, and
      -- swig4ada at its 'class H5CPP_DLL IntType'. Where g++ tells of errors
      -- (Compiler.syntax_Errors) in a chosen header of C++ which includes nothing, and which no
      -- other chosen includes, the headers of the folders which find_Missing looks in which include
      -- it, outside any doubtful part and any declaration, are tried, the nearest first, and that
      -- after which g++ tells of the fewest errors, fewer than of the header alone, and stops at no
      -- fatal error which it did not, is Added, so that the draft follows it, as one which its
      -- users include, and orders the header where it includes it. g++ is given the header again
      -- after it, as it may not read it there. Only of a header which includes nothing, as
      -- find_Missing does not look over a draft of C++, for which g++ takes some 0.6 s.
      --
      is
         package Folder_Maps is new ada.Containers.indefinite_ordered_Maps (String, Filenames.Vector, "=" => Filenames.Vectors."=");

         most_Tries : constant := 4;     -- Of the includers of a header, as g++ reads what each includes.

         Folders : Filenames.Vector;     -- Those to look in, the nearest first, once they are needed,
         Listed  : Folder_Maps.Map;      -- and the headers in each.
         Lone    : Filenames.Vector;     -- The chosen which include nothing, and which no other chosen includes.
         Found   : Boolean := False;


         function Listing (Folder : in String) return Filenames.Vector
         --
         -- The headers of the Folder, by their names.
         --
         is
            use ada.Directories;

            the_Search : Search_Type;
            the_Entry  : Directory_Entry_Type;
         begin
            if not Listed.contains (Folder)
            then
               declare
                  Result : Filenames.Vector;
               begin
                  start_Search (the_Search, Folder, "", [Ordinary_File => True, others => False]);

                  while more_Entries (the_Search)
                  loop
                     get_next_Entry (the_Search, the_Entry);

                     if Extension (simple_Name (the_Entry)) in "h" | "hh" | "hpp" | "hxx" | "h++" | "H"
                     then
                        Result.append (Folder & "/" & simple_Name (the_Entry));
                     end if;
                  end loop;

                  end_Search (the_Search);
                  Sorting.sort (Result);
                  Listed.insert (Folder, Result);

               exception
                  when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                     Listed.insert (Folder, Filenames.Vectors.empty_Vector);
               end;
            end if;

            return Listed (Folder);
         end Listing;


         function includes (Includer : in String;   Filename : in String) return Boolean
         --
         -- Whether the Includer includes the header, outside any doubtful part and any declaration.
         -- It is read only where its text has the header's name.
         --
         is
         begin
            if ada.Strings.fixed.Index (text_File.load (Includer), ada.Directories.simple_Name (Filename)) = 0
            then
               return False;
            end if;

            load (Includer);

            return (for some Each of the_Headers (Includer).Includes => not Each.is_Doubtful
                                                                        and then not Each.in_Declaration
                                                                        and then found_Header (Each, Includer) = Filename);
         end includes;

      begin
         if not is_CPP
         then
            return;
         end if;

         for Each of Outer
         loop
            if Chosen.contains (Each)
            then
               load (Each);

               if the_Headers (Each).Includes.is_Empty
               then
                  Lone.append (Each);
               end if;
            end if;
         end loop;

         for Each of Lone
         loop
            declare
               Stops       :          Header.Name_Set;
               Errors      : constant Natural := Compiler.syntax_Errors ([Each], Options, Stops);
               Best        :          unbounded_String;
               best_Errors :          Natural := Errors;
               Tries       :          Natural := 0;
            begin
               if Errors > 0
               then
                  if Folders.is_Empty
                  then
                     Folders := library_Folders;

                     for Other of Chosen     -- One of a system's folder itself, as HDF5's H5IntType.h of /usr/include.
                     loop
                        declare
                           Folder : constant String := ada.Directories.containing_Directory (Other);
                        begin
                           if         Filenames.system_Folders.contains (Folder)
                             and then not Folders.contains (Folder)
                           then
                              Folders.append (Folder);
                           end if;
                        end;
                     end loop;
                  end if;

                  Searching:
                  for Folder of Folders
                  loop
                     for Includer of Listing (Folder)
                     loop
                        exit Searching when Tries = most_Tries;

                        if         Includer /= Each
                          and then includes (Includer, Each)
                        then
                           Tries := Tries + 1;

                           declare
                              new_Stops : Header.Name_Set;
                              Count     : constant Natural := Compiler.syntax_Errors ([Includer, Each], Options, new_Stops);
                           begin
                              if         Count < best_Errors
                                and then new_Stops.is_Subset (of_Set => Stops)
                              then
                                 Best        := to_unbounded_String (Includer);
                                 best_Errors := Count;
                              end if;
                           end;
                        end if;
                     end loop;
                  end loop Searching;

                  if Best /= ""
                  then
                     declare
                        Host  : constant String := to_String (Best);
                        Names :          Header.Name_Set := (if Hosts.contains (Host) then Hosts (Host) else Header.Name_Sets.empty_Set);
                     begin
                        if not Added.contains (Host)
                        then
                           Added.append (Host);
                           Used_Of.include (Host, Header.Name_Sets.empty_Set);
                        end if;

                        Names.include (included_Name (Each));
                        Hosts.include (Host, Names);
                        Found := True;
                     end;
                  end if;
               end if;
            end;
         end loop;

         if Found
         then
            order;
         end if;
      end find_Includers;



      procedure find_own_Errors
      --
      -- swig4ada defines SWIG of itself, and the compiler of the wrapper does not, so a header
      -- may stop swig4ada at an '#error' where it is defined, which the compiler does not see:
      -- protobuf's arena.h has '#ifdef SWIG' '#error "You cannot SWIG proto headers"', at
      -- which every draft of TensorFlow's which follows protobuf stopped. Where swig4ada is sure
      -- to see such an '#error' of a header of the draft, and not with SWIG undefined
      -- (Header.seen_Errors), the draft undefines it ahead of the headers (SWIG_Erring), so that
      -- swig4ada reads them as the compiler does, and the draft reads them so too (modules_Ahead).
      --
      is
         procedure check (Filename : in String;   Ahead : in Header.Known_Macros)
         is
            Unset : Header.Known_Macros := Ahead;
         begin
            Unset.Undefined.include ("SWIG");

            if         SWIG_Erring = ""
              and then (for some Names of the_Headers (Filename).erring_Tests => Names.contains ("SWIG"))
              and then Header.seen_Errors (text_File.load (Filename), is_CPP, (if asks_Home (Filename, Unset) then Header.at_Home (Unset, Filename) else Unset))
                     < Header.seen_Errors (text_File.load (Filename), is_CPP, (if asks_Home (Filename, Ahead) then Header.at_Home (Ahead, Filename) else Ahead))
            then
               SWIG_Erring := to_unbounded_String (Filename);
            end if;
         end check;

         Last : Natural := 0;     -- The last of the Ordered which has an '#error' that tests SWIG.

      begin
         for Each in Ordered.first_Index .. Ordered.last_Index
         loop
            if (for some Names of the_Headers (Ordered (Each)).erring_Tests => Names.contains ("SWIG"))
            then
               Last := Each;
            end if;
         end loop;

         if Last /= 0
         then
            ahead_of_Headers := modules_Ahead;
            read_Ahead (Last, check'Access);
         end if;
      end find_own_Errors;



      procedure find_Umbrellas
      --
      -- A library may stop a compiler at an '#error' in each of its headers unless a macro is
      -- defined which but its main header defines, ahead of including the others, so that its
      -- users include that alone: GTK's "Only <gtk/gtk.h> can be included directly.", where
      -- gtk.h has not defined __GTK_H_INSIDE__, and GLib's, clutter's, WebKit's and the like.
      -- So swig4ada stops at a draft of any other, and the compiler of its wrapper would too.
      -- Each macro which such an '#error' needs defined not to be seen
      -- (Header.Item.erring_Names), and which may not be defined ahead of it already, is looked
      -- for in the headers of the folders from that of the header up to its root, and then of
      -- those of the chosen (add_Folders), the nearest first, as one which a header defines
      -- ahead of an include (Header.Item.given_Definitions), and of those found, the fewest
      -- under which swig4ada sees the fewest '#error's (Header.clearing_Macros) are Umbrellas,
      -- each defined as that header defines it, in the code ahead of its includes, and for
      -- swig4ada ahead of the headers. Not one which a header of the draft defines, as its own
      -- guard, which would hide it. Each of the library's headers is read once a draft for the
      -- macros which it defines (Header.defined_Names), and only one which defines the name is
      -- read whole.
      --
      is
         Folders : Filenames.Vector;           -- The library's, once they are needed,
         Listed  : Name_Set_Maps.Map;          -- and the headers in each of those looked in, by their names.
         Defines : Name_Set_Maps.Map;          -- Of each header which has been looked in, the macros which it defines, as each is read but once.
         Found   : Header.Definition_Map;      -- Of each name which is looked for, its definition, where one is found,
         Where   : Header.Definition_Map;      -- and the header which has it,
         Looked  : Header.Name_Set;            -- and all which are.
         Own     : Header.Name_Set;            -- Those which the ordered define.
         Picked  : Header.Name_Set;            -- Of the Found, those which clear an '#error'.


         function is_Header (Name : in String) return Boolean
         --
         -- Whether a file of the Name may be a header: of C or C++, or without an extension, as
         -- Eigen's modules (Eigen/Core).
         --
         is
            Dot : constant Natural := ada.Strings.fixed.Index (Name, ".", Going => ada.Strings.Backward);
         begin
            return         Dot = 0
                   or else Name (Dot .. Name'Last) in ".h" | ".hh" | ".hpp" | ".hxx" | ".H";
         end is_Header;


         function Listing (Folder : in String) return Header.Name_Set
         --
         -- The headers of the Folder (is_Header), by their names.
         --
         is
            use ada.Directories;

            the_Search : Search_Type;
            the_Entry  : Directory_Entry_Type;
         begin
            if not Listed.contains (Folder)
            then
               declare
                  Result : Header.Name_Set;
               begin
                  start_Search (the_Search, Folder, "", [Ordinary_File => True, others => False]);

                  while more_Entries (the_Search)
                  loop
                     get_next_Entry (the_Search, the_Entry);

                     if is_Header (simple_Name (the_Entry))
                     then
                        Result.include (Folder & "/" & simple_Name (the_Entry));
                     end if;
                  end loop;

                  end_Search (the_Search);
                  Listed.insert (Folder, Result);

               exception
                  when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                     Listed.insert (Folder, Header.Name_Sets.empty_Set);
               end;
            end if;

            return Listed (Folder);
         end Listing;


         procedure look_for (Name : in String;   Tester : in String)
         --
         -- The header which defines the macro of the Name ahead of an include, and its definition:
         -- the nearest to the Tester, from its folder up, as gtk-4.0/gdk/gdk.h of gdkconfig.h,
         -- which gsk's headers include, else to the chosen headers.
         --
         is
            Near : Filenames.Vector;
         begin
            if Looked.contains (Name)
            then
               return;
            end if;

            Looked.include (Name);

            if Folders.is_Empty
            then
               Folders := library_Folders;
            end if;

            add_Folders (Tester, To => Near);

            for Each of Folders
            loop
               add (Each, To => Near);
            end loop;

            for Folder of Near
            loop
               for Each of Listing (Folder)
               loop
                  if not Defines.contains (Each)
                  then
                     Defines.insert (Each, Header.defined_Names (text_File.load (Each)));
                  end if;

                  if Defines (Each).contains (Name)     -- As only such a header is read whole.
                  then
                     declare
                        the_Header : constant Header.Item := Header.to_Header (text_File.load (Each));
                     begin
                        if the_Header.given_Definitions.contains (Name)
                        then
                           Found.insert (Name, to_String (the_Header.given_Definitions (Name).first_Element.Text));
                           Where.insert (Name, Each);
                           return;
                        end if;
                     end;
                  end if;
               end loop;
            end loop;
         end look_for;


         procedure clear (Filename : in String;   Ahead : in Header.Known_Macros)
         --
         -- Chooses those which clear an '#error' of the header, where they do.
         --
         is
            Candidates : Header.Name_Set;
         begin
            for Each of the_Headers (Filename).erring_Names
            loop
               if not (Own.contains (Each) or else Ahead.Names.contains (Each))     -- As one which may be defined leaves the '#error' doubtful.
               then
                  look_for (Each, Tester => Filename);

                  if Found.contains (Each)
                  then
                     Candidates.include (Each);
                  end if;
               end if;
            end loop;

            if not Candidates.is_Empty     -- As the header need not be read else.
            then
               Picked.union (Header.clearing_Macros (text_File.load (Filename), as_CPP, (if asks_Home (Filename, Ahead) then Header.at_Home (Ahead, Filename) else Ahead),
                                                     Macros     => Found,
                                                     Candidates => Candidates,
                                                     Given      => Picked));
            end if;
         end clear;


         Last : Natural := 0;     -- The last of the Ordered which has an '#error' that needs a macro.

      begin
         for Each in Ordered.first_Index .. Ordered.last_Index
         loop
            Own.union (the_Headers (Ordered (Each)).Macros);

            if not the_Headers (Ordered (Each)).erring_Names.is_Empty
            then
               Last := Each;
            end if;
         end loop;

         if Last = 0
         then
            return;
         end if;

         ahead_of_Headers := modules_Ahead;
         read_Ahead (Last, clear'Access);

         for Each of Header.with_Bodies (Picked, Found)     -- As they are read with those which their bodies name.
         loop
            Umbrellas  .insert (Each, Found (Each));
            Umbrella_Of.insert (Each, Where (Each));
         end loop;
      end find_Umbrellas;



      procedure find_Hidden
      --
      -- A header may declare a function which a macro of its name, with parameters, hides, as
      -- HDF5's H5Gpublic.h declares H5Gcreate_async, and then defines it as a macro which calls
      -- it with more arguments ('H5Gcreate_async (__FILE__, __func__, __LINE__, __VA_ARGS__)'),
      -- or as tcl.h defines Tcl_DumpActiveMemory and two others as nothing, after its include of
      -- tclDecls.h, which declares them. The wrapper's call of such a function would expand the
      -- macro, so where the libraries export the function, or the macro calls it, as HDF5's
      -- does, the draft undefines the macro after the includes of its code, and the wrapper
      -- calls the function; not where neither, as the macro may call another which they export,
      -- as tcl.h's Tcl_InitStubs does Tcl_PkgInitStubsCheck. Of each of the Ordered, they are
      -- the functions which swig4ada sees it declare (Declaration.Contents), but only where its
      -- code (not the bodies of its macros) has the name of such a macro, as most have none.
      --
      -- Only a draft of C is looked over, as the headers of C++ use such macros in the bodies of
      -- their functions, which made TensorFlow's drafts read some hundreds of headers each for
      -- nothing, and drafting take 24% longer.
      --
      is
         Macros : Header.Name_Set;     -- Those of the Ordered which have parameters.
      begin
         if is_CPP
         then
            return;
         end if;

         for Each of Ordered
         loop
            Macros.union (the_Headers (Each).function_Macros);
         end loop;

         if Macros.is_Empty
         then
            return;
         end if;

         for Each of Ordered
         loop
            declare
               Named : Header.Name_Set := Header.Name_Sets.intersection (Macros, Header.Name_Sets.difference (the_Headers (Each).Names,
                                                                                                             the_Headers (Each).body_Names));
               Names : Header.Name_Set;
            begin
               for Name in the_Headers (Each).called_Names.iterate     -- A call of the macro, as LLVM's OMP.inc has 'llvm_unreachable ("...");'
               loop                                                     -- outside the body of a function, of which it is a part.
                  Named.exclude (Header.Definition_Maps.Key (Name));
               end loop;

               if not Named.is_Empty
               then
                  declare
                     Functions : constant Filenames.Vector := Declaration.Contents (text_File.load (Each), is_CPP => False).Names (Declaration.Functions);
                  begin
                     for Name of Functions
                     loop
                        if Named.contains (Name)
                        then
                           Names.include (Name);
                        end if;
                     end loop;
                  end;

                  if not Names.is_Empty
                  then
                     Hidden.insert (Each, Names);
                  end if;
               end if;
            end;
         end loop;
      end find_Hidden;



      procedure add_Limits
      --
      -- swig4ada does not follow an include, so it has none of the limits of C which the
      -- system's <stdint.h>, <limits.h> and <float.h> define ('UINT32_MAX', 'CHAR_BIT',
      -- 'FLT_RADIX'), nor the options of POSIX of its <unistd.h> ('_POSIX_THREADS';
      -- Compiler.limit_Names), which a compiler has from them. A header which tests
      -- one is read otherwise: LLVM's DataTypes.h stops it at an '#error' where 'UINT32_MAX' is
      -- not defined, protobuf's upb at a line which is an error on purpose where 'UINTPTR_MAX'
      -- is not, boost's integer_traits.hpp at an '#error' where 'WCHAR_MIN' and 'WCHAR_MAX' are
      -- not, and its cstdfloat_types.hpp at one where 'FLT_RADIX' is not; and php's main/php.h
      -- makes MAXPATHLEN the 'PATH_MAX' of POSIX, else 256, the size of php_stream_dirent's
      -- d_name, which the wrapper's check of its layout found 4096; and boost's
      -- detail/posix_features.hpp defines BOOST_HAS_PTHREADS by the '_POSIX_THREADS' of
      -- <unistd.h>, as asio's detail/config.hpp does BOOST_ASIO_HAS_THREADS, by which it lays out
      -- its conditionally_enabled_event. Each which a header tests is defined ahead of the
      -- headers, as the headers of the C and C++ libraries which they include define it (Compiler.included_Macros: those named without a folder, or in
      -- 'sys/', as gcc would else read whole the other libraries which a library uses, as
      -- boost's geometry does the rest of boost, for the same drafts, and one which is quoted,
      -- where the library does not have it, as the compiler then looks for it where it does for
      -- those between '<' and '>'), with those which its body names; but not one which they do
      -- not define, as 'UINTPTR_MAX' of rhash.h, which tests it but includes only <stdio.h>, so
      -- the compiler does not see its 'uintptr_t'; nor one which a header defines, as one which
      -- has its own where the system has none; nor one which may be defined ahead of them
      -- already, as by the options; nor one of swig4ada's limits.i, where the draft includes it,
      -- as where a header uses or tests one (file_Limits), whose wrapper checks that the
      -- compiler agrees, though one may be named by the body of another, as 'SCHAR_MAX' is by
      -- 'CHAR_MAX', which limits.i does not define. It comes ahead of the standard and the
      -- macros of the platform, as an '#error' which it hides does not count for them.
      --
      -- Where swig4ada is given '-platform-macros', it defines the limits of <limits.h> and
      -- <stdint.h> itself, whatever the headers include, so each of those which a header tests
      -- but the headers of the system which they include do not define, as 'UINTPTR_MAX' of
      -- rhash.h, is undefined ahead of the headers, so that swig4ada sees what the compiler sees.
      --
      is
         Limits   : constant Header.Name_Set := Compiler.limit_Names;
         of_File  : constant Header.Name_Set := (if are_Used (file_Limits) then file_Limits else Header.Name_Sets.empty_Set);     -- As limits.i is included.
         Own      : Header.Name_Set;      -- Those which the headers define,
         Tested   : Header.Name_Set;      -- and those of the Limits which they test,
         Given    : Header.Name_Set;      -- and of those, the ones which '-platform-macros' defines,
         Includes : Filenames.Vector;     -- and the headers of the system which they include ('stdint.h'),
         Chosen   : Header.Name_Set;      -- and the Tested which those define, with what their bodies name,
         Undone   : Header.Name_Set;      -- and the Given which they do not.
      begin
         for Each of Ordered
         loop
            Own.union (the_Headers (Each).Macros);
            Tested.union (the_Headers (Each).tested_Names.intersection (Limits));
         end loop;

         Tested.difference (Own);
         Tested.difference (of_File);

         for Each of Tested
         loop
            if ahead_of_Headers.Predefined.contains (Each)
            then
               Given.include (Each);
            end if;
         end loop;

         Tested.difference (ahead_of_Headers.Names);

         if Tested.is_Empty and then Given.is_Empty     -- As gcc need not be asked.
         then
            return;
         end if;

         for Each of Ordered
         loop
            for the_Include of the_Headers (Each).Includes
            loop
               declare
                  Name : constant String := to_String (the_Include.Name);
               begin
                  if         is_Made (the_Include, Includer => Each)
                    and then (        ada.Strings.fixed.Index (Name, "/") = 0     -- Of the C and C++ libraries ('stdint.h', 'cstdint'),
                              or else (Name'Length > 4 and then Name (Name'First .. Name'First + 3) = "sys/"))
                    and then found_Header (the_Include, Includer => Each) = ""     -- not of the library, quoted or not.
                  then
                     Filenames.add (Name, To => Includes);
                  end if;
               end;
            end loop;
         end loop;

         declare
            System  : constant Header.Definition_Map := Compiler.included_Macros (Includes, as_CPP, Options);
            Defined : Header.Name_Set;     -- Of the Tested, those which the System defines.
         begin
            for Each of Tested
            loop
               if System.contains (Each)
               then
                  Defined.include (Each);
               end if;
            end loop;

            for Each of Header.with_Bodies (Defined, System)
            loop
               if not (        Own                   .contains (Each)
                       or else ahead_of_Headers.Names.contains (Each)
                       or else of_File               .contains (Each))
               then
                  Chosen.include (Each);
               end if;
            end loop;

            for Each of Given
            loop
               if not System.contains (Each)
               then
                  Undone.include (Each);
               end if;
            end loop;

            if not Undone.is_Empty
            then
               add_Line ("// swig4ada defines these limits of C, which the headers test, by -platform-macros, but the system's");
               add_Line ("// headers which they include do not, so a compiler does not see them.");

               for Each of Undone
               loop
                  add_Line ("#undef " & Each);
                  ahead_of_Headers.Predefined.exclude (Each);
                  ahead_of_Headers.Names     .exclude (Each);
               end loop;

               add_Line;
            end if;

            if not Chosen.is_Empty
            then
               add_Line ("// swig4ada does not read the system's headers, so these limits of C, which the headers test, are");
               add_Line ("// defined as the system's headers which they include define them.");

               for Each of Chosen
               loop
                  add_Line (Module.define_Line (System (Each)));
                  note_Defined (Each, System (Each));
               end loop;

               add_Line;
               ahead_of_Headers.Names.union (Chosen);
            end if;
         end;
      end add_Limits;



      procedure merge (Odd : in Header.Definition_Map;   To : in out Header.Definition_Map)
      --
      -- Adds each of the Odd names, or groups, of a header, with the macros of where it is.
      --
      is
      begin
         for Each in Odd.Iterate
         loop
            Header.add_Odd (Header.Definition_Maps.Key (Each), Where => Odd (Each), To => To);
         end loop;
      end merge;



      is_Elsewhere_Asked : Boolean := False;          -- Whether gcc has been asked of the includes which the draft does not follow,
      the_Elsewhere      : Header.Definition_Map;     -- and what it told (asked_Elsewhere).


      function asked_Elsewhere return Header.Definition_Map
      --
      -- The macros which gcc defines after the includes which the draft does not follow
      -- (unfollowed_Includes), asked once a draft, as the odd names and the '#error's may both
      -- want them.
      --
      is
      begin
         if not is_Elsewhere_Asked
         then
            the_Elsewhere      := Compiler.included_Macros (unfollowed_Includes, as_CPP, Options, Undoing => undoing_Includes);
            is_Elsewhere_Asked := True;
         end if;

         return the_Elsewhere;
      end asked_Elsewhere;



      procedure add_Attributes
      --
      -- swig4ada reads no header of another library, so a macro of one which the headers have
      -- between the name of an alias and its '=' (Header.Item.attribute_Names), where only an
      -- attribute may be, reads to it as a name, and it stops: thrust's functional.h has 'using
      -- first_argument_type _CCCL_ALIAS_ATTRIBUTE (CCCL_DEPRECATED) = T;', of libcudacxx's
      -- attributes.h, whose body is but its arguments, so that it is no attribute to
      -- add_Declaring, which takes those which gcc defines as attributes. Each such which the
      -- headers do not define, and which may not be defined ahead of them, where swig4ada may
      -- see it, is defined as nothing, with any arguments, as swig4ada needs no attribute, and gcc
      -- need not be asked.
      --
      is
         Own   : Header.Name_Set;           -- Those which the headers define,
         Names : Header.Definition_Map;     -- and those of aliases, each to the macros of where it is,
         Taken : Header.Name_Set;           -- and of them, those defined.
      begin
         if (for all Each of Ordered => the_Headers (Each).attribute_Names.is_Empty)
         then
            return;
         end if;

         for Each of Ordered
         loop
            Own.union (the_Headers (Each).Macros);
            merge (the_Headers (Each).attribute_Names, To => Names);
         end loop;

         for Each in Names.Iterate
         loop
            declare
               use ada.Strings.fixed;

               Key  : constant String  := Header.Definition_Maps.Key (Each);     -- As "A", or "A(...)" of arguments.
               Last : constant Natural := (if Index (Key, "(") = 0 then Key'Last else Index (Key, "(") - 1);
               Name :          String renames Key (Key'First .. Last);
            begin
               if         not Own                   .contains (Name)
                 and then not ahead_of_Headers.Names.contains (Name)
                 and then not Taken                 .contains (Name)
                 and then Header.may_See (Names (Each), Ahead => ahead_of_Headers.Names, Defined => Own)
               then
                  if Taken.is_Empty
                  then
                     add_Line ("// swig4ada reads no header of another library, so these, which the headers have where only an attribute");
                     add_Line ("// may be, between the name of an alias and its '=', are defined as nothing.");
                  end if;

                  add_Line ("#define " & Key);
                  Taken.include (Name);
               end if;
            end;
         end loop;

         if not Taken.is_Empty
         then
            add_Line;
            ahead_of_Headers.Names.union (Taken);
         end if;
      end add_Attributes;



      function reached_Heads (Own : in Header.Name_Set) return Header.Name_Set
      --
      -- The macros of another library which a call of one of the headers' own, which their code
      -- uses as a declaration (Header.Item.called_Names), where swig4ada may see it, expands to a
      -- call of, as its body begins with a call of that, or of another of theirs which does so,
      -- and so on (Header.Item.called_Heads), and which may not be defined ahead of them: thrust's
      -- cpp_dialect.h has 'THRUST_COMPILER_DEPRECATION (C++ 17);' where libcudacxx's
      -- _CCCL_STD_VER is less than 2011, as it is to swig4ada, which reads no header of
      -- libcudacxx, and its THRUST_COMP_DEPR_IMPL, which that calls, calls libcudacxx's
      -- _CCCL_PRAGMA, at which swig4ada stopped. But not one which a header tests, as an X-macro
      -- which its includer is to define: clang's OpenCLImageTypes.def defines IMAGE_READ_TYPE as
      -- a call of GENERIC_IMAGE_TYPE_EXT only within '#elif defined (GENERIC_IMAGE_TYPE_EXT)', and
      -- gcc was asked of it in each of clang-tidy's drafts, for nothing. The Own are those which
      -- the headers define. The heads of each are looked up as it is come to.
      --
      is
         Result : Header.Name_Set;
         Seen   : Header.Name_Set;
         Queue  : Filenames.Vector;
         Next   : Positive := 1;

         function is_Tested (Name : in String) return Boolean
         is (for some Each of Ordered => the_Headers (Each).tested_Names.contains (Name));

      begin
         for Each of Ordered
         loop
            for Called in the_Headers (Each).called_Names.Iterate
            loop
               declare
                  Name : constant String := Header.Definition_Maps.Key (Called);
               begin
                  if         Own.contains (Name)
                    and then not Seen.contains (Name)
                    and then not ahead_of_Headers.Names.contains (Name)
                    and then Header.may_See (Header.Definition_Maps.Element (Called), Ahead => ahead_of_Headers.Names, Defined => Own)
                  then
                     Seen .include (Name);
                     Queue.append  (Name);
                  end if;
               end;
            end loop;
         end loop;

         while Next <= Queue.last_Index
         loop
            for Each of Ordered
            loop
               if the_Headers (Each).called_Heads.contains (Queue (Next))
               then
                  for Head of Header.Names_of (to_String (the_Headers (Each).called_Heads (Queue (Next))))
                  loop
                     if not Seen.contains (Head)
                     then
                        Seen.include (Head);

                        if Own.contains (Head)
                        then
                           Queue.append (Head);

                        elsif         not ahead_of_Headers.Names.contains (Head)
                              and then not is_Tested (Head)
                        then
                           Result.include (Head);
                        end if;
                     end if;
                  end loop;
               end if;
            end loop;

            Next := Next + 1;
         end loop;

         return Result;
      end reached_Heads;



      procedure add_Declaring
      --
      -- swig4ada reads no header of the system nor of another library, and defines no macro of
      -- a compiler, so a macro which one of those defines as an attribute reads to it as a name
      -- where only a macro may be (Header.Item.odd_Names), and stops it: glibmm's 'G_GNUC_PURE',
      -- of glib, pipewire's 'SPA_SENTINEL', of spa, glibc's '__BEGIN_DECLS' and '__THROW', of
      -- its sys/cdefs.h. Where the headers have such a name, which they do not define and may
      -- not be defined ahead of them, gcc is asked (Compiler.included_Macros) of the includes
      -- which the draft does not follow, of the system and of other libraries, and each macro
      -- which the headers name (Header.Item.Names) that it defines as but attributes, pragmas
      -- and the keywords of a declaration (Header.declaring_Definition), as gcc's 'extern' of
      -- HDF5's 'H5_DLLVAR', and that they do not define, is defined ahead of them so, less what
      -- swig4ada may do without: '#define G_GNUC_PURE', '%define H5_DLLVAR extern %enddef'; and
      -- the macros which those keep, as the name of a namespace, as gcc defines them, with those
      -- which their bodies name (libcudacxx's _LIBCUDACXX_ABI_NAMESPACE, of the namespace of
      -- _LIBCUDACXX_BEGIN_NAMESPACE_STD). A
      -- name in a part which swig4ada does not see (Header.may_See) is passed over: one which a
      -- macro defined ahead hides, as upb's 'Error, UINTPTR_MAX is undefined', within '#ifndef
      -- UINTPTR_MAX', which is a limit, or one which needs a macro that neither the draft nor the
      -- headers define, as LLVM's '__int64' within '#ifdef _MSC_VER'.
      --
      -- Of those where only a macro may be, one which gcc defines as a whole declaration, which
      -- ends in a ';', is defined so too, as Python's 'PyObject_HEAD PyObject ob_base;', which
      -- pybind11's common.h has ahead of the other members of 'struct instance'. And one which the
      -- headers define, but only where swig4ada does not see it, as for compilers which it is not,
      -- is defined as nothing, as they would else have it undefined: pybind11's common.h defines
      -- PYBIND11_WARNING_PUSH and PYBIND11_WARNING_POP only for MSVC, Intel's, clang and gcc, as
      -- pragmas, and has them where only a macro may be. But not one which a header tests, as
      -- to define it changes what swig4ada sees: gmp.h has its inline functions only where
      -- __GMP_EXTERN_INLINE is defined, and protobuf's port_def.inc stops at an '#error' where
      -- PROTOBUF_NOINLINE is defined ahead of it.
      --
      -- Where gcc is so asked, or a call of the headers' own expands to one of another library's
      -- (reached_Heads), as their code may then reach more of them, as thrust's does libcudacxx's
      -- by THRUST_NAMESPACE_BEGIN (but not those, which add_Called defines as gcc does for a
      -- compiler which is not GNU C), each other macro which the body of a macro of the headers
      -- names, where their code expands that, or a macro whose body names it, and so on (is_Reached),
      -- but which their code does not name (the rules above take those which need it) outside
      -- the bodies of functions, which swig4ada passes over, which they neither define nor test,
      -- which may not be defined ahead, and which gcc defines of another library, not of itself
      -- nor of the C or C++ library (Compiler.library_Names, as g++'s 'NULL' is '__null'), is
      -- defined as gcc defines it, with those which its body names or pastes together
      -- (Header.with_Pasted): thrust's namespace.h defines THRUST_NAMESPACE_BEGIN, which each of
      -- its headers uses, as 'inline namespace _CCCL_PP_SPLICE_WITH (_, THRUST, ...) {', of
      -- libcudacxx's cuda/__cccl/preprocessor.h. The names are checked from the cheapest test up,
      -- and only those which the bodies of macros name, as to follow every name of the headers
      -- made TensorFlow's and boost's drafts take 0.5 s longer each.
      --
      is
         Own      : Header.Name_Set;           -- Those which the headers define,
         Used     : Header.Name_Set;           -- and those which they name,
         Odd      : Header.Definition_Map;     -- and those where only a macro may be,
         Groups   : Header.Definition_Map;     -- and the groups of which one must be, each to the macros of where it is,
         Heads    : Header.Name_Set;           -- and those of other libraries which calls of their own reach (reached_Heads),
         Borrowed : Header.Name_Set;           -- and those which their code reaches ahead of their own definitions (Header.Item.borrowed_Names).


         function is_Known (Name : in String) return Boolean
         is (Own.contains (Name) or else ahead_of_Headers.Names.contains (Name));

         function any_Known (Group : in String) return Boolean     -- As "size_t DNNL_API f", where the library defines DNNL_API.
         is (for some Each of Header.Names_of (Group) => is_Known (Each));

         function is_Unseen (Where : in String) return Boolean
         is (not Header.may_See (Where, Ahead => ahead_of_Headers.Names, Defined => Own));


         function is_Whole (Definition : in String;   Elsewhere : in Header.Definition_Map;
                                                      Depth     : in Natural := 0) return Boolean
         --
         -- Whether the Definition, as a Definition_Map has it, is of a macro without parameters
         -- whose body is a whole declaration, which ends in a ';', or in the ':' of an access
         -- specifier, but for macros of the Elsewhere after it which are but what swig4ada may do
         -- without (Header.declaring_Definition leaves but their heads), as Qt's Q_OBJECT, which
         -- declares the members of the meta-object of its class, from a 'public:', and ends with
         -- 'private: ... QT_WARNING_POP QT_ANNOTATE_CLASS (qt_qobject, "")'; or whose body so ends
         -- in a macro of the Elsewhere whose body is so, as Q_GADGET is 'Q_GADGET_EXPORT ()', which
         -- ends in QT_OBJECT_GADGET_COMMON and such, at a Depth of such macros.
         --
         is
            use ada.Strings.fixed;

            function head_Last (Text : in String) return Natural
            --
            -- Where the head of the Text, a definition, ends: its name, and the parameters which
            -- follow that without a blank between, as Header.body_First has it.
            --
            is
               Cursor : Natural := Text'First - 1;
            begin
               while Cursor < Text'Last and then Header.is_Word (Text (Cursor + 1))
               loop
                  Cursor := Cursor + 1;
               end loop;

               if         Cursor < Text'Last
                 and then Text (Cursor + 1) = '('
               then
                  declare
                     the_End : constant Natural := Index (Text (Cursor + 1 .. Text'Last), ")");
                  begin
                     Cursor := (if the_End = 0 then Text'Last else the_End);
                  end;
               end if;

               return Cursor;
            end head_Last;


            function is_Nothing (Name : in String) return Boolean
            --
            -- Whether the macro of the Name is but what swig4ada may do without.
            --
            is
               its_Definition : constant String := Elsewhere (Name);
               Reduced        : constant String := Header.declaring_Definition (its_Definition, Elsewhere);
            begin
               return     Reduced /= ""
                 and then Reduced = trim (its_Definition (its_Definition'First .. head_Last (its_Definition)), ada.Strings.Both);
            end is_Nothing;


            Head  : constant Natural := head_Last (Definition);
            First : constant Natural := Index_non_Blank (Definition (Head + 1 .. Definition'Last));
            Last  :          Natural := Index_non_Blank (Definition, Going => ada.Strings.Backward);
         begin
            if        Head < Definition'First
              or else First = 0
              or else (Depth = 0 and then Index (Definition (Definition'First .. Head), "(") /= 0)
            then
               return False;
            end if;

            loop
               if Last < First
               then
                  return False;

               elsif Definition (Last) = ';'
               then
                  return True;

               elsif         Definition (Last) = ':'
                 and then (         Last = First
                           or else Definition (Last - 1) /= ':')
               then
                  declare
                     Word_Last : constant Natural := Index_non_Blank (Definition (First .. Last - 1), Going => ada.Strings.Backward);
                  begin
                     return     Word_Last /= 0
                       and then (   (Word_Last - 5 >= First and then Definition (Word_Last - 5 .. Word_Last) in "public" | "private")
                                 or (Word_Last - 8 >= First and then Definition (Word_Last - 8 .. Word_Last) = "protected"));
                  end;
               end if;

               declare
                  Word_Last  : Natural := Last;     -- The last piece, a name, or one with its arguments.
                  Word_First : Natural;
               begin
                  if Definition (Last) = ')'
                  then
                     declare
                        Level : Natural := 0;
                     begin
                        Word_Last := 0;

                        for Each in reverse First .. Last
                        loop
                           if Definition (Each) = ')'
                           then
                              Level := Level + 1;

                           elsif Definition (Each) = '('
                           then
                              Level := Level - 1;

                              if Level = 0
                              then
                                 Word_Last := Index_non_Blank (Definition (First .. Each - 1), Going => ada.Strings.Backward);
                                 exit;
                              end if;
                           end if;
                        end loop;
                     end;

                     if Word_Last = 0
                     then
                        return False;
                     end if;
                  end if;

                  if not Header.is_Word (Definition (Word_Last))
                  then
                     return False;
                  end if;

                  Word_First := Word_Last;

                  while Word_First > First and then Header.is_Word (Definition (Word_First - 1))
                  loop
                     Word_First := Word_First - 1;
                  end loop;

                  declare
                     Word : constant String := Definition (Word_First .. Word_Last);
                  begin
                     if not Elsewhere.contains (Word)
                     then
                        return False;

                     elsif not is_Nothing (Word)     -- As Q_GADGET's call, or Q_GADGET_EXPORT's QT_OBJECT_GADGET_COMMON, which ends in a ';'.
                     then
                        return Depth < 10 and then is_Whole (Elsewhere (Word), Elsewhere, Depth + 1);
                     end if;

                     Last := Index_non_Blank (Definition (First .. Word_First - 1), Going => ada.Strings.Backward);
                  end;
               end;
            end loop;
         end is_Whole;


         procedure hide_Own
         --
         -- Defines as nothing those of the Odd, and of the names which the headers call where a
         -- declaration begins (Header.Item.called_Names), with any arguments, which the headers
         -- define only where swig4ada does not see it, of which a header which defines one is read
         -- as swig4ada sees it: mad.h's 'MAD_DEPRECATED_MSG ("...")' ahead of 'extern char const
         -- mad_version[];', which it defines for gcc, MSVC and C23 alone. Not one which the headers
         -- have both ways, as either definition would leave the other's uses as they are, nor one
         -- called which they define without parameters, as curl's 'ssize_t' for Windows, which its
         -- 'typedef ssize_t (Curl_send) (...)' has as a type, nor one which a header defines outside
         -- any doubtful part, though it may undefine it after (Header.Item.outright_Macros). Then,
         -- of those which no header so read defines, the uses too are read as swig4ada sees the
         -- header (Header.may_See takes a part for one which may be seen where it can not tell, as
         -- lz4frame.h's '#if defined (LZ4F_STATIC_LINKING_ONLY) && ...'), as words of its code,
         -- outside directives, as the text which Header.as_Seen gives has the directive which
         -- begins a part for C++ alone, but not that which ends it, so is no header to read again.
         --
         is
            Called     : Header.Definition_Map;
            Functions  : Header.Name_Set;     -- Those which the headers define with parameters.
            Candidates : Header.Name_Set;     -- Of the Odd,
            as_Called  : Header.Name_Set;     -- and of the Called,
            Seen       : Header.Name_Set;     -- and of both, those which a header defines where swig4ada may see it,
            Used       : Header.Name_Set;     -- and those which it has where swig4ada may see it.


            procedure add_Code_Words (Text : in String;   Words : in Header.Name_Set)
            --
            -- Adds to the Used those of the Words which the Text has as words, on lines which are
            -- not directives, nor go on from one which ends in a backslash.
            --
            is
               at_Start     : Boolean   := True;      -- Of a line, but for blanks.
               in_Directive : Boolean   := False;
               First        : Natural   := 0;         -- Of the word being read, else 0.
               Previous     : Character := ' ';       -- The latest character but blanks.

               procedure end_Word (Last : in Natural)
               is
               begin
                  if         First /= 0
                    and then not in_Directive
                    and then Words.contains (Text (First .. Last))
                  then
                     Used.include (Text (First .. Last));
                  end if;

                  First := 0;
               end end_Word;

            begin
               for Each in Text'Range
               loop
                  declare
                     Char : constant Character := Text (Each);
                  begin
                     if is_Word (Char)
                     then
                        if First = 0
                        then
                           First := Each;
                        end if;
                     else
                        end_Word (Each - 1);
                     end if;

                     if Char = ASCII.LF
                     then
                        in_Directive := in_Directive and then Previous = '\';
                        at_Start     := True;
                        Previous     := ' ';

                     elsif Char not in ' ' | ASCII.HT | ASCII.CR
                     then
                        if at_Start and then Char = '#'
                        then
                           in_Directive := True;
                        end if;

                        at_Start := False;
                        Previous := Char;
                     end if;
                  end;
               end loop;

               end_Word (Text'Last);
            end add_Code_Words;


            function is_Candidate (Name : in String;   Where : in String) return Boolean
            is (        Own.contains (Name)
                and then not ahead_of_Headers.Names.contains (Name)
                and then not is_Unseen (Where)
                and then not (for some File of Ordered =>         the_Headers (File).outright_Macros.contains (Name)      -- As it is seen there,
                                                          or else the_Headers (File).tested_Names   .contains (Name)));   -- or decides what is.


            for_Uses : Boolean := False;     -- Whether the headers are read for the uses of the candidates, else for their definitions.


            function is_Concerned (Filename : in String) return Boolean     -- Whether the header defines one, or uses one, as for_Uses.
            is
               the_Header : Header.Item renames the_Headers (Filename);
            begin
               if for_Uses
               then
                  return        (for some Each of Candidates => the_Header.odd_Names   .contains (Each))
                        or else (for some Each of as_Called  => the_Header.called_Names.contains (Each));
               end if;

               return the_Header.Macros.overlap (Candidates) or else the_Header.Macros.overlap (as_Called);
            end is_Concerned;


            procedure take (Filename : in String;   Ahead : in Header.Known_Macros)
            is
            begin
               if is_Concerned (Filename)
               then
                  declare
                     Text : constant String := Header.as_Seen (text_File.load (Filename), as_CPP, (if asks_Home (Filename, Ahead) then Header.at_Home (Ahead, Filename) else Ahead));
                  begin
                     if for_Uses
                     then   add_Code_Words (Text, Candidates.union (as_Called));
                     else   Seen.union (Header.defined_Names (Text));
                     end if;
                  end;
               end if;
            end take;


            procedure read_Concerned     -- Each header up to the last which is concerned, as those after it need not be read.
            is
               Last : Natural := 0;
            begin
               for Each in Ordered.first_Index .. Ordered.last_Index
               loop
                  if is_Concerned (Ordered (Each))
                  then
                     Last := Each;
                  end if;
               end loop;

               read_Ahead (Last, take'Access);
            end read_Concerned;

         begin
            for Each of Ordered
            loop
               merge (the_Headers (Each).called_Names, To => Called);
               Functions.union (the_Headers (Each).function_Macros);
            end loop;

            for Each in Odd.Iterate
            loop
               if         is_Candidate (Header.Definition_Maps.Key (Each), Odd (Each))
                 and then not Called   .contains (Header.Definition_Maps.Key (Each))
                 and then not Functions.contains (Header.Definition_Maps.Key (Each))
               then
                  Candidates.include (Header.Definition_Maps.Key (Each));
               end if;
            end loop;

            for Each in Called.Iterate
            loop
               if         is_Candidate (Header.Definition_Maps.Key (Each), Called (Each))
                 and then not Odd.contains       (Header.Definition_Maps.Key (Each))
                 and then     Functions.contains (Header.Definition_Maps.Key (Each))
               then
                  as_Called.include (Header.Definition_Maps.Key (Each));
               end if;
            end loop;

            if Candidates.is_Empty and as_Called.is_Empty
            then
               return;
            end if;

            -- The definitions are read first, as most are seen somewhere, as absl's ABSL_NAMESPACE_BEGIN, which each of its
            -- headers uses, and the uses only of the rest.
            --
            read_Concerned;

            Candidates.difference (Seen);
            as_Called .difference (Seen);

            if Candidates.is_Empty and as_Called.is_Empty
            then
               return;
            end if;

            for_Uses := True;
            read_Concerned;

            Candidates.intersection (Used);
            as_Called .intersection (Used);

            if not (Candidates.is_Empty and as_Called.is_Empty)
            then
               add_Line ("// The headers define these only where swig4ada does not see it, as for compilers which it is not,");
               add_Line ("// and have them where only a macro may be, so they are defined as nothing.");

               for Each of Candidates
               loop
                  add_Line ("#define " & Each);
               end loop;

               for Each of as_Called
               loop
                  add_Line ("#define " & Each & "(...)");
               end loop;

               add_Line;
               ahead_of_Headers.Names.union (Candidates);
               ahead_of_Headers.Names.union (as_Called);
            end if;
         end hide_Own;

      begin
         for Each of Ordered
         loop
            Own .union (the_Headers (Each).Macros);
            Used.union (the_Headers (Each).Names);
            merge (the_Headers (Each).odd_Names,  To => Odd);
            merge (the_Headers (Each).odd_Groups, To => Groups);
         end loop;

         hide_Own;
         Heads := reached_Heads (Own);

         for Each of Ordered
         loop
            for Name of the_Headers (Each).borrowed_Names
            loop
               if         not ahead_of_Headers.Names.contains (Name)
                 and then (for all Other of Ordered => not (         the_Headers (Other).Macros       .contains (Name)     -- As it would be redefined,
                                                            and then not the_Headers (Other).undone_Macros.contains (Name)))
                 and then (for all Other of Ordered => not the_Headers (Other).tested_Names.contains (Name))                 -- and not an X-macro, as LLVM's
               then                                                                                                           -- OMPKinds.def tests and
                  Borrowed.include (Name);                                                                                    -- undefines OMP_REQUIRES_TRAIT.
               end if;
            end loop;
         end loop;

         if         (for all Each in Odd   .Iterate => is_Known  (Header.Definition_Maps.Key (Each)) or else is_Unseen (Odd    (Each)))
           and then (for all Each in Groups.Iterate => any_Known (Header.Definition_Maps.Key (Each)) or else is_Unseen (Groups (Each)))
           and then Heads   .is_Empty     -- As where a call of their own reaches another library's, their code may reach more.
           and then Borrowed.is_Empty
         then
            return;     -- As gcc need not be asked.
         end if;

         declare
            Elsewhere : constant Header.Definition_Map := asked_Elsewhere;
            Defined   : Header.Name_Set;
         begin
            for Each of Used
            loop
               if         Elsewhere.contains (Each)
                 and then not Own                   .contains (Each)
                 and then not ahead_of_Headers.Names.contains (Each)
                 and then Header.declaring_Definition (Elsewhere (Each), Elsewhere) /= ""
               then
                  if Defined.is_Empty
                  then
                     add_Line ("// swig4ada reads no header of the system nor of another library, and defines no macro of a");
                     add_Line ("// compiler, so these, which the headers use, are defined as gcc defines them, less attributes.");
                  end if;

                  add_Line (Module.define_Line (Header.declaring_Definition (Elsewhere (Each), Elsewhere)));
                  Defined.include (Each);
               end if;
            end loop;

            declare
               Spelled : Header.Name_Set;     -- The macros which those kept name, as the name of a namespace,
               Named   : Header.Name_Set;     -- and those which their bodies name or paste together.
            begin
               for Each of Defined
               loop
                  for Name of Header.Names_of (Header.declaring_Definition (Elsewhere (Each), Elsewhere))
                  loop
                     if         Elsewhere.contains (Name)
                       and then not is_Known (Name)
                       and then not Defined.contains (Name)
                     then
                        Spelled.include (Name);
                     end if;
                  end loop;
               end loop;

               for Each of Header.with_Pasted (Spelled, Elsewhere)     -- As libcudacxx's '_CCCL_PP_SPLICE_WITH_IMPL ## N', of thrust's and cub's.
               loop
                  if not (is_Known (Each) or else Defined.contains (Each))
                  then
                     Named.include (Each);
                  end if;
               end loop;

               if not Named.is_Empty
               then
                  add_Line ("// So are these, which they name, as the name of a namespace, with those which their bodies name or paste together.");

                  for Each of Named
                  loop
                     add_Line (Module.define_Line (Elsewhere (Each), Among => Elsewhere));
                  end loop;

                  Defined.union (Named);
               end if;
            end;

            declare
               Whole : Header.Name_Set;     -- Of the Odd, those which gcc defines as a whole declaration,
               Named : Header.Name_Set;     -- and those which their bodies name, which it defines.
            begin
               for Each in Odd.Iterate
               loop
                  declare
                     Name : constant String := Header.Definition_Maps.Key (Each);
                  begin
                     if         Elsewhere.contains (Name)
                       and then not is_Known        (Name)
                       and then not Defined.contains (Name)
                       and then not is_Unseen (Odd (Each))
                       and then is_Whole (Elsewhere (Name), Elsewhere)
                     then
                        Whole.include (Name);
                     end if;
                  end;
               end loop;

               for Each of Header.with_Bodies (Whole, Elsewhere)
               loop
                  if not (is_Known (Each) or else Defined.contains (Each))
                  then
                     Named.include (Each);
                  end if;
               end loop;

               if not Named.is_Empty
               then
                  if Defined.is_Empty
                  then
                     add_Line ("// swig4ada reads no header of the system nor of another library, so these, which the headers have");
                     add_Line ("// where only a macro may be, are defined as gcc defines them, as each is a whole declaration.");
                  else
                     add_Line ("// So are these, which the headers have where only a macro may be, as each is a whole declaration.");
                  end if;

                  for Each of Named
                  loop
                     add_Line (Module.define_Line (Elsewhere (Each), Among => Elsewhere));
                  end loop;

                  Defined.union (Named);
               end if;
            end;

            declare
               Items   : constant array (1 .. Natural (Ordered.Length)) of Header_Maps.Cursor     -- The headers, each found once.
                         := [for Each in 1 .. Natural (Ordered.Length) => the_Headers.find (Ordered (Each))];

               Grouped : Header.Name_Set;            -- The names of the odd groups, which the rules above take.
               Live    : Header.Name_Set;            -- Those which a header names in its code or expands,
               Dead    : Header.Name_Set;            -- and those which none does,
               Unused  : Header.Name_Set;            -- and those no macro naming which, and so on, is either.
               Library : Header.Name_Set;            -- Those of the C and C++ library, once a name has come to them,
               is_Told : Boolean := False;           -- as they are asked of gcc.
               Start   : Header.Name_Set;            -- Those of other libraries which the bodies of the headers' macros name,
               Foreign : Header.Name_Set;            -- and those which their bodies name or paste together.


               function is_Readable (Definition : in String) return Boolean
               --
               -- Whether swig4ada reads the Definition, as it stops at one which pastes what can not
               -- be pasted ('_CCCL_PP_DEC_IMPL_TAG0 ~ ##~'), though no expansion of it does so.
               --
               is
                  use ada.Strings.fixed;

                  Paste : Natural := Index (Definition, "##");
                  Next  : Natural;
               begin
                  while Paste /= 0
                  loop
                     Next := Index_non_Blank (Definition, From => Paste + 2);

                     if         Next /= 0
                       and then not (ada.Characters.handling.is_Alphanumeric (Definition (Next)) or else Definition (Next) = '_')
                     then
                        return False;
                     end if;

                     Paste := Index (Definition, "##", From => Paste + 2);
                  end loop;

                  return True;
               end is_Readable;


               function is_Taken (Name : in String) return Boolean
               --
               -- Whether a header tests it, as to define it changes what swig4ada sees, or calls it,
               -- which add_Called takes.
               --
               is
               begin
                  for Each of Items
                  loop
                     if        the_Headers (Each).tested_Names.contains (Name)
                       or else the_Headers (Each).called_Names.contains (Name)
                     then
                        return True;
                     end if;
                  end loop;

                  return False;
               end is_Taken;


               function is_Code (Name : in String) return Boolean
               --
               -- Whether a header names it outside the bodies of its macros and functions.
               --
               is
               begin
                  for Each of Items
                  loop
                     if         the_Headers (Each).Names.contains (Name)
                       and then not the_Headers (Each).body_Names    .contains (Name)
                       and then not the_Headers (Each).expanded_Names.contains (Name)
                       and then not the_Headers (Each).inner_Names   .contains (Name)
                     then
                        return True;
                     end if;
                  end loop;

                  return False;
               end is_Code;


               function is_Live (Name : in String) return Boolean
               --
               -- Whether a header names it in its code, as is_Code, or expands it, as its code names a
               -- macro whose body names it, and so on (the expanded_Names, which are of the Names).
               --
               is
               begin
                  if Live.contains (Name)
                  then
                     return True;

                  elsif Dead.contains (Name)
                  then
                     return False;
                  end if;

                  for Each of Items
                  loop
                     if         the_Headers (Each).Names.contains (Name)
                       and then (        the_Headers (Each).expanded_Names.contains (Name)
                                 or else (    not the_Headers (Each).body_Names .contains (Name)
                                          and not the_Headers (Each).inner_Names.contains (Name)))
                     then
                        Live.insert (Name);
                        return True;
                     end if;
                  end loop;

                  Dead.insert (Name);
                  return False;
               end is_Live;


               function is_Reached (Name : in String) return Boolean
               --
               -- Whether a macro whose body names it is expanded where swig4ada reads the headers: a
               -- header names it in its code, or expands it, or so on of a macro whose body names
               -- that one (the body_Users), as clutter's casts name GObject's G_TYPE_CHECK_INSTANCE_CAST
               -- and no header uses them.
               --
               is
                  most_Users : constant := 1_000;

                  Seen  : Header.Name_Set;
                  Queue : Filenames.Vector;
                  Next  : Positive := 1;
               begin
                  Queue.append (Name);
                  Seen .include (Name);

                  while         Next <= Queue.last_Index
                       and then Next <= most_Users
                  loop
                     declare
                        Used : constant String := Queue (Next);
                     begin
                        for Each of Items
                        loop
                           if the_Headers (Each).body_Users.contains (Used)
                           then
                              for User of Header.Names_of (to_String (the_Headers (Each).body_Users (Used)))
                              loop
                                 if is_Live (User)
                                 then
                                    return True;

                                 elsif         not Seen  .contains (User)
                                       and then not Unused.contains (User)
                                 then
                                    Seen .include (User);
                                    Queue.append  (User);
                                 end if;
                              end loop;
                           end if;
                        end loop;
                     end;

                     Next := Next + 1;
                  end loop;

                  if Next > Queue.last_Index     -- As all were looked at.
                  then
                     Unused.union   (Seen);
                     Unused.exclude (Name);     -- As it was not itself looked at.
                  end if;

                  return False;
               end is_Reached;


               function is_Library (Name : in String) return Boolean
               is
               begin
                  if not is_Told
                  then
                     Library := Compiler.library_Names (as_CPP);
                     is_Told := True;
                  end if;

                  return Library.contains (Name);
               end is_Library;


               function may_be_Other (Name : in String) return Boolean     -- The cheaper checks first,
               is (         Elsewhere.contains (Name)
                   and then not is_Known          (Name)
                   and then not Defined .contains (Name)
                   and then not Odd     .contains (Name)
                   and then not Grouped .contains (Name)
                   and then not Heads   .contains (Name)     -- As add_Called defines them as for a compiler which is not GNU C.
                   and then is_Readable (Elsewhere (Name))
                   and then not is_Taken (Name));


               function is_Other (Name : in String) return Boolean     -- and gcc's of the library last.
               is (         may_be_Other (Name)
                   and then not is_Library (Name));     -- As 'NULL', which g++ defines as '__null'.

            begin
               for Each in Groups.Iterate
               loop
                  Grouped.union (Header.Names_of (Header.Definition_Maps.Key (Each)));
               end loop;

               for Each of Items
               loop
                  for Name of the_Headers (Each).body_Names
                  loop
                     if         not Start.contains (Name)
                       and then may_be_Other (Name)
                       and then not is_Code (Name)     -- As the rules above take one there where only a macro may be.
                       and then is_Reached (Name)
                       and then not is_Library (Name)
                     then
                        Start.include (Name);
                     end if;
                  end loop;

                  for Name of the_Headers (Each).expanded_Names
                  loop
                     if         not Start.contains (Name)
                       and then may_be_Other (Name)
                       and then not is_Code (Name)
                       and then not is_Library (Name)
                     then
                        Start.include (Name);
                     end if;
                  end loop;
               end loop;

               if not Start.is_Empty
               then
                  for Each of Header.with_Pasted (Start, Elsewhere)
                  loop
                     if is_Other (Each)
                     then
                        Foreign.include (Each);
                     end if;
                  end loop;
               end if;

               if not Foreign.is_Empty
               then
                  if Defined.is_Empty
                  then
                     add_Line ("// swig4ada reads no header of another library, so these of other libraries, which the headers' macros name,");
                     add_Line ("// are defined as gcc defines them, with those which their bodies name or paste together.");
                  else
                     add_Line ("// So are these of other libraries, which the headers' macros name, with those which their bodies name or paste together.");
                  end if;

                  for Each of Foreign
                  loop
                     add_Line (Module.define_Line (Elsewhere (Each), Among => Elsewhere));
                  end loop;

                  Defined.union (Foreign);
               end if;
            end;

            declare
               Taken : Header.Name_Set;     -- Of the Borrowed, those which gcc defines of another library,
               Named : Header.Name_Set;     -- and those which their bodies name.


               function has_Parameters (Name : in String) return Boolean     -- As tcl.h's Tcl_EvalObj, a function which tclDecls.h declares,
               is                                                                 -- which it then undefines, and defines as a macro.
                  Definition : constant String := Elsewhere.Element (Name);
               begin
                  return         Definition'Length > Name'Length
                         and then Definition (Definition'First + Name'Length) = '(';
               end has_Parameters;

            begin
               for Each of Borrowed
               loop
                  if         Elsewhere.contains (Each)
                    and then not Defined.contains (Each)
                    and then not has_Parameters (Each)
                  then
                     Taken.include (Each);
                  end if;
               end loop;

               if not Taken.is_Empty
               then
                  declare
                     Library : constant Header.Name_Set := Compiler.library_Names (as_CPP);     -- As 'NULL'.
                  begin
                     for Each of Header.with_Bodies (Taken, Elsewhere)
                     loop
                        if         Elsewhere.contains (Each)
                          and then not Library.contains (Each)
                          and then (Taken.contains (Each) or else not (is_Known (Each) or else Defined.contains (Each)))
                        then
                           Named.include (Each);
                        end if;
                     end loop;
                  end;
               end if;

               if not Named.is_Empty
               then
                  if Defined.is_Empty
                  then
                     add_Line ("// swig4ada reads no header of another library, so these, which the headers' code uses ahead of their own");
                     add_Line ("// definitions of them, are defined as gcc defines them, with those which their bodies name.");
                  else
                     add_Line ("// So are these, which the headers' code uses ahead of their own definitions of them, with those which their bodies name.");
                  end if;

                  for Each of Named
                  loop
                     add_Line (Module.define_Line (Elsewhere (Each), Among => Elsewhere));
                  end loop;

                  Defined.union (Named);
               end if;
            end;

            if not Defined.is_Empty
            then
               add_Line;
               ahead_of_Headers.Names.union (Defined);
            end if;
         end;
      end add_Declaring;



      procedure add_Called
      --
      -- Nor does swig4ada know a macro of another library which the headers use as a declaration,
      -- or the start of one (Header.Item.called_Names), as GLib's 'G_DEFINE_AUTOPTR_CLEANUP_FUNC
      -- (ClutterActor, g_object_unref)' and spa's 'SPA_DEFINE_AUTOPTR_CLEANUP (...)', which it
      -- reads as a function without a type, and stops at. Where the headers have such a name,
      -- which they do not define and may not be defined ahead of them, in a part which swig4ada
      -- may see, gcc is asked of the includes which the draft does not follow, as of the odd
      -- names, but as a compiler which is not GNU C (Compiler.included_Macros), and each which
      -- it defines is defined ahead of the headers as it does, with those which its body names:
      -- so as the other library defines it for any compiler but gcc, as GLib defines its
      -- cleanups as nothing, where for gcc it defines functions which free by '__attribute__
      -- ((cleanup))', which swig4ada would bind. So too where swig4ada is given
      -- '-compiler-macros', as GNU C: spa's 'SPA_DEFINE_AUTO_CLEANUP (pw_strv, char **, ...)'
      -- then defined '_spa_auto_cleanup_func_pw_strv (__typeof__ (char **) *thing)', whose
      -- type a C wrapper wrote as 'decltype (char **)', and 20 of pipewire's drafts which built
      -- stopped at it.
      --
      -- So is a macro of another library which a call of one of the headers' own expands to a
      -- call of (reached_Heads). And where gcc is so asked, so are the macros which it defines of
      -- another library which the bodies of the headers' own macros, which their code expands,
      -- name (Header.Item.expanded_Names), but those which add_Declaring has defined, with those
      -- which their bodies name or paste together: 2geom's multi-index.h has boost's
      -- 'BOOST_PP_REPEAT_FROM_TO (0, GEOM_SL_MAX_RANK, GEOM_SL_MAKE_MULTI_INDEX, unused)', whose
      -- own macro's body has 'make_multi_index (BOOST_PP_ENUM_PARAMS (N, size_t i))', and as it
      -- has no odd name, add_Declaring asks gcc nothing, and the wrapper took the address of a
      -- function of the parameter 'BOOST_PP_ENUM_PARAMS (0, size_t i)'.
      --
      is
         Own    : Header.Name_Set;           -- Those which the headers define,
         Called : Header.Definition_Map;     -- and those of macros which they use as declarations, each to the macros of where it is,
         Names  : Header.Name_Set;           -- and of the called, those which may be of another library.
      begin
         for Each of Ordered
         loop
            Own.union (the_Headers (Each).Macros);
            merge (the_Headers (Each).called_Names, To => Called);
         end loop;

         Names := reached_Heads (Own);

         for Each in Called.Iterate
         loop
            declare
               Name : constant String := Header.Definition_Maps.Key (Each);
            begin
               if         not Own                   .contains (Name)
                 and then not ahead_of_Headers.Names.contains (Name)
                 and then Header.may_See (Called (Each), Ahead => ahead_of_Headers.Names, Defined => Own)
               then
                  Names.include (Name);
               end if;
            end;
         end loop;

         if Names.is_Empty     -- As gcc need not be asked.
         then
            return;
         end if;

         declare
            Elsewhere : constant Header.Definition_Map := Compiler.included_Macros (unfollowed_Includes, as_CPP, Options, as_GNU  => False,
                                                                                                                          Undoing => undoing_Includes);
            Defined   : Header.Name_Set;     -- Of the Names, those which gcc so defines,
            Chosen    : Header.Name_Set;     -- and those which their bodies name, but those which the headers define or may be defined ahead.
         begin
            for Each of Names
            loop
               if Elsewhere.contains (Each)
               then
                  Defined.include (Each);
               end if;
            end loop;

            for Each of Header.with_Pasted (Defined, Elsewhere)     -- As boost's BOOST_PP_REPEAT_FROM_TO, which pastes the names of tables.
            loop
               if not (        Own                   .contains (Each)
                       or else ahead_of_Headers.Names.contains (Each))
               then
                  Chosen.include (Each);
               end if;
            end loop;

            if not Chosen.is_Empty
            then
               add_Line ("// swig4ada reads no header of another library, so these, which the headers use where only a macro may be, are");
               add_Line ("// defined as gcc defines them for a compiler which is not GNU C, which declares no functions to clean up.");

               for Each of Chosen
               loop
                  add_Line (Module.define_Line (Elsewhere (Each), Among => Elsewhere));
               end loop;

               ahead_of_Headers.Names.union (Chosen);

               declare
                  Start   : Header.Name_Set;     -- Those which the bodies of their own macros, which their code expands, name,
                  Reached : Header.Name_Set;     -- with those which their bodies name or paste together.
               begin
                  for Each of Ordered
                  loop
                     for Name of the_Headers (Each).expanded_Names
                     loop
                        if         Elsewhere.contains (Name)
                          and then not Own                   .contains (Name)
                          and then not ahead_of_Headers.Names.contains (Name)
                          and then (for all Other of Ordered => not the_Headers (Other).tested_Names.contains (Name))     -- As an X-macro of its includer's.
                        then
                           Start.include (Name);
                        end if;
                     end loop;
                  end loop;

                  if not Start.is_Empty     -- As the library is asked of only then.
                  then
                     declare
                        Library : constant Header.Name_Set := Compiler.library_Names (as_CPP);     -- As 'NULL'.
                     begin
                        Start.difference (Library);

                        for Each of Header.with_Pasted (Start, Elsewhere)
                        loop
                           if not (        Own                   .contains (Each)
                                   or else ahead_of_Headers.Names.contains (Each)
                                   or else Library               .contains (Each)
                                   or else Header.is_Keyword (Each))     -- As '__attribute__', which glibc's sys/cdefs.h defines as nothing for a
                           then                                           -- compiler which is not GNU C, by which swig4ada lays out a structure.
                              Reached.include (Each);
                           end if;
                        end loop;
                     end;
                  end if;

                  if not Reached.is_Empty
                  then
                     add_Line ("// So are these of other libraries, which the headers' macros name, with those which their bodies name or paste together.");

                     for Each of Reached
                     loop
                        add_Line (Module.define_Line (Elsewhere (Each), Among => Elsewhere));
                     end loop;

                     ahead_of_Headers.Names.union (Reached);
                  end if;
               end;

               add_Line;
            end if;
         end;
      end add_Called;



      procedure add_Clearing
      --
      -- Nor does swig4ada read the headers of another library which a header includes, so a
      -- header which tests a macro of one is read otherwise than gcc reads it, and may stop it at
      -- an '#error': GStreamer's gstidstr.h lays out 'GstIdStr' by GLib's 'GLIB_SIZEOF_VOID_P',
      -- of glibconfig.h, and is an '#error' ("Only 32 bit and 64 bit pointers supported
      -- currently") where that is neither 8 nor 4, as it is 0 to swig4ada. Where swig4ada is sure
      -- to see an '#error' whose parts test a macro (Header.seen_Error_Tests) that the headers
      -- do not define, and which may not be defined ahead of them, nor is gcc's own (Compiler.
      -- own_Names), nor a limit of C (add_Limits), nor swig4ada's own ('SWIG', of protobuf's "You
      -- cannot SWIG proto headers"), gcc is asked of the includes which the draft does not
      -- follow, as of the odd names (asked_Elsewhere), and of those which it defines, the fewest
      -- which clear such an '#error' (Header.clearing_Macros) are defined ahead of the headers as
      -- it defines them, with those which their bodies name, but gcc's own, but for those of the
      -- platform. Only a header which has an '#error' whose parts test such a macro (Header.
      -- Item.erring_Tests) is read for it, under the standard and with the macros of the
      -- platform which are chosen, and gcc is not asked where swig4ada is sure to see none of
      -- them: to take every macro which a header that has an '#error' tests ('_MSC_VER',
      -- 'NDEBUG') made drafting take 10% longer, mostly TensorFlow's, and those around any of its
      -- '#error's, where swig4ada is sure to see one, 2.5% (absl's policy_checks.h, whose
      -- "Abseil assumes CHAR_BIT == 8" it sees, and whose others test '_MSC_VER').
      --
      is
         Own     : Header.Name_Set;     -- Those which the headers define,
         Unknown : Header.Name_Set;     -- and those which the parts around an '#error' test, which may be of another library.


         -- A header of which swig4ada is sure to see an '#error' whose parts test some of the
         -- Unknown, with the macros which may be defined ahead of it, and those which it tests.
         --
         type Reading is
            record
               Filename : unbounded_String;
               Ahead    : Header.Known_Macros;
               Tested   : Header.Name_Set;
            end record;

         package Reading_Vectors is new ada.Containers.Vectors (Positive, Reading);

         Erring : Reading_Vectors.Vector;


         function may_Clear (Filename : in String) return Boolean
         is (for some Names of the_Headers (Filename).erring_Tests => Names.overlap (Unknown));


         procedure gather (Filename : in String;   Ahead : in Header.Known_Macros)
         is
         begin
            if may_Clear (Filename)
            then
               declare
                  Tested : constant Header.Name_Set := Header.seen_Error_Tests (text_File.load (Filename), as_CPP, (if asks_Home (Filename, Ahead) then Header.at_Home (Ahead, Filename) else Ahead),
                                                                                the_Headers (Filename).erring_Tests).intersection (Unknown);
               begin
                  if not Tested.is_Empty
                  then
                     Erring.append (Reading' (to_unbounded_String (Filename), Ahead, Tested));
                  end if;
               end;
            end if;
         end gather;


         Last : Natural := 0;     -- The last of the Ordered which may need them.

      begin
         for Each of Ordered
         loop
            Own.union (the_Headers (Each).Macros);

            for Names of the_Headers (Each).erring_Tests
            loop
               Unknown.union (Names);
            end loop;
         end loop;

         Unknown.difference (Own);
         Unknown.difference (ahead_of_Headers.Names);
         Unknown.difference (Compiler.own_Names (as_CPP));
         Unknown.difference (Compiler.limit_Names);

         declare
            So_Far : constant Header.Name_Set := Unknown;
         begin
            for Each of So_Far
            loop
               if Each'Length >= 4 and then Each (Each'First .. Each'First + 3) = "SWIG"     -- As swig4ada defines them itself.
               then
                  Unknown.delete (Each);
               end if;
            end loop;
         end;

         if Unknown.is_Empty
         then
            return;
         end if;

         for Each in Ordered.first_Index .. Ordered.last_Index
         loop
            if may_Clear (Ordered (Each))
            then
               Last := Each;
            end if;
         end loop;

         read_Ahead (Last, gather'Access);

         if Erring.is_Empty     -- As gcc need not be asked.
         then
            return;
         end if;

         declare
            Elsewhere  : constant Header.Definition_Map := asked_Elsewhere;
            gcc_Own    : constant Header.Name_Set       := Compiler.own_Names (as_CPP);
            of_Gcc     : constant Header.Definition_Map := Compiler.platform_Macros;
            Values     :          Header.Definition_Map;     -- Those which gcc defines after the includes, but its own, but for those of the platform,
            Candidates :          Header.Name_Set;           -- and of the Unknown, those which it so defines,
            Chosen     :          Header.Name_Set;           -- and the fewest which clear the '#error's.
         begin
            for Each in Elsewhere.Iterate
            loop
               declare
                  Name : constant String := Header.Definition_Maps.Key (Each);
               begin
                  if not gcc_Own.contains (Name) or else of_Gcc.contains (Name)
                  then
                     Values.insert (Name, Header.Definition_Maps.Element (Each));
                  end if;
               end;
            end loop;

            for Each of Unknown
            loop
               if Values.contains (Each)
               then
                  Candidates.include (Each);
               end if;
            end loop;

            if Candidates.is_Empty
            then
               return;
            end if;

            for Each of Erring
            loop
               declare
                  Filename : constant String          := to_String (Each.Filename);
                  Tested   : constant Header.Name_Set := Each.Tested.intersection (Candidates);
               begin
                  if         not Tested.is_Empty
                    and then not Tested.is_subset (Chosen)
                  then
                     Chosen.union (Header.clearing_Macros (text_File.load (Filename), as_CPP, (if asks_Home (Filename, Each.Ahead) then Header.at_Home (Each.Ahead, Filename) else Each.Ahead),
                                                           Macros     => Values,
                                                           Candidates => Tested,
                                                           Given      => Chosen));
                  end if;
               end;
            end loop;

            if not Chosen.is_Empty
            then
               add_Line ("// swig4ada reads no header of another library, so the headers would stop it at an #error without");
               add_Line ("// these, which they test, as the headers of the other libraries define them for gcc.");

               for Each of Header.with_Bodies (Chosen, Values)
               loop
                  if not (        Own                   .contains (Each)
                          or else ahead_of_Headers.Names.contains (Each))
                  then
                     add_Line (Module.define_Line (Values (Each), Among => Values));
                     note_Defined (Each, Values (Each));
                  end if;
               end loop;

               add_Line;
               ahead_of_Headers.Names.union (Header.with_Bodies (Chosen, Values));
            end if;
         end;
      end add_Clearing;


      function is_Defined_Elsewhere (Unknown    : in Header.Name_Set;
                                     by_Gcc_too : in Boolean := False) return Boolean
      --
      -- Whether the file of an include which the draft does not follow (unfollowed_Includes, of
      -- those which gcc makes where by_Gcc_too), as gcc finds it in its own folders or in those
      -- of the Options (not those which it includes in turn), has a '#define' of one of the
      -- Unknown, which is cheaper than a run of gcc.
      --
      is
         use ada.Strings.fixed;

         Folders : Filenames.Vector;


         function defines_Any (Text : in String) return Boolean
         is
            Place : Natural := Index (Text, "define");
            Next  : Natural;
         begin
            while Place /= 0
            loop
               Next := Place + 6;

               if         Next < Text'Last
                 and then Text (Next) in ' ' | HT
               then
                  Next := Index_non_Blank (Text, From => Next);

                  if Next /= 0
                  then
                     declare
                        Last : Natural := Next - 1;
                     begin
                        while Last < Text'Last and then is_Word (Text (Last + 1))
                        loop
                           Last := Last + 1;
                        end loop;

                        if         Last >= Next
                          and then Unknown.contains (Text (Next .. Last))
                        then
                           return True;
                        end if;
                     end;
                  end if;
               end if;

               Place := Index (Text, "define", From => Place + 6);
            end loop;

            return False;
         end defines_Any;

      begin
         for Each of Compiler.Words_of (Options)
         loop
            if Each'Length > 2 and then Each (Each'First .. Each'First + 1) = "-I"
            then
               Folders.append (Each (Each'First + 2 .. Each'Last));
            end if;
         end loop;

         Folders.append (Compiler.search_Folders (as_CPP));

         for Name of unfollowed_Includes (by_Gcc_too)
         loop
            for Folder of Folders
            loop
               declare
                  Found : constant String := absolute (Name, Folder => Folder);
               begin
                  if is_Readable (Found)
                  then
                     if defines_Any (text_File.load (Found))
                     then
                        return True;
                     end if;

                     exit;     -- The first which gcc finds.
                  end if;
               end;
            end loop;
         end loop;

         return False;
      end is_Defined_Elsewhere;



      procedure add_Members
      --
      -- Nor are the members of a structure what gcc reads where the conditions of the parts
      -- within its braces test a macro of another library: glibc's ieee754.h lays out the bit
      -- fields of 'union ieee754_float' within '#if __BYTE_ORDER == __BIG_ENDIAN' and '#if
      -- __BYTE_ORDER == __LITTLE_ENDIAN', of glibc's bits/endian.h, which it includes, and
      -- swig4ada, which reads no header of the C library, took each for true, as 0 == 0, so that
      -- each structure had both orders of its bit fields, and the wrapper's check of its size
      -- failed. Each macro which such a condition of a header of the draft tests (Header.Item.
      -- layout_Tests), which the headers do not define, and which may not be defined ahead of
      -- them, nor is gcc's own, nor a limit of C, nor swig4ada's own, and which gcc defines
      -- after the includes which the draft does not follow (asked_Elsewhere), is defined ahead of
      -- the headers as gcc defines it, with those which its body names, but gcc's own, but for
      -- those of the platform. Only where gcc has been asked of the macros of the other libraries
      -- for the rules above, as to ask it for these alone made drafting take 5.7% longer, for
      -- nothing, mostly for the likes of _MSC_VER; or where such a condition compares two of them
      -- with each other (Header.Item.layout_Pairs), which swig4ada takes for '0 == 0', as alsa's
      -- ump_msg.h has '#if __BYTE_ORDER == __BIG_ENDIAN' within each of its structures, of which
      -- alsa/seqmid.h's draft asked gcc nothing else; or where the file of an include which the
      -- draft does not follow has a '#define' of one (is_Defined_Elsewhere), as itclInt.h has
      -- the member cmdNum of ItclClassCmdInfo within '#if TCL_MAJOR_VERSION == 8', of tcl.h,
      -- which swig4ada took for '0 == 8', so that the wrapper's check of its layout failed, where
      -- itcl's drafts asked gcc nothing else. A tested macro which the headers define
      -- tests those which its body names, by their sure definitions (Header.Item.sure_Values),
      -- and theirs: syslog-ng's stats-compat.h has the members of 'StatsByteCounter' within '#if
      -- STATS_COUNTER_MAX_VALUE < UINT64_MAX', which its stats-counter.h defines as GLib's
      -- G_MAXSIZE, which swig4ada took for 0, so that it saw the members which gcc, on a 64-bit
      -- platform, does not; and gcc is asked for such a name, but a keyword or a number, as for a
      -- pair, as the draft of syslog-ng's batched_ack_tracker.h asked it nothing else.
      --
      is
         Own     : Header.Name_Set;     -- Those which the headers define,
         Unknown : Header.Name_Set;     -- and those which the conditions within their structures test, which may be of another library,
         Reached : Header.Name_Set;     -- and of those, the ones which but the bodies of the headers' macros name.


         function is_Compared return Boolean
         --
         -- Whether such a condition compares two of the Unknown with each other.
         --
         is
         begin
            for Each of Ordered
            loop
               for Pair of the_Headers (Each).layout_Pairs
               loop
                  declare
                     Blank : constant Natural := ada.Strings.fixed.Index (Pair, " ");
                  begin
                     if         Unknown.contains (Pair (Pair'First .. Blank - 1))
                       and then Unknown.contains (Pair (Blank + 1 .. Pair'Last))
                     then
                        return True;
                     end if;
                  end;
               end loop;
            end loop;

            return False;
         end is_Compared;

      begin
         for Each of Ordered
         loop
            Own    .union (the_Headers (Each).Macros);
            Unknown.union (the_Headers (Each).layout_Tests);
         end loop;

         if Unknown.overlap (Own)
         then
            declare
               Defined : Header.Definition_Map;     -- The sure definitions of the headers, the latest of each.
            begin
               for Each of Ordered
               loop
                  for Cursor in the_Headers (Each).sure_Values.Iterate
                  loop
                     Defined.include (Header.Definition_Maps.Key (Cursor), Header.Definition_Maps.Element (Cursor));
                  end loop;
               end loop;

               declare
                  Pending : Header.Name_Set := Unknown;     -- Those whose bodies are still to be read,
                  Read    : Header.Name_Set;                -- and those which have been.
               begin
                  while not Pending.is_Empty
                  loop
                     declare
                        Name : constant String := Pending.first_Element;
                     begin
                        Pending.delete_First;
                        Read   .include (Name);
                        Unknown.include (Name);

                        if Defined.contains (Name)
                        then
                           for Each of Header.Names_of (Defined (Name))
                           loop
                              if         not Read.contains (Each)
                                and then not Unknown.contains (Each)
                                and then not Header.is_Keyword (Each)
                                and then Each (Each'First) not in '0' .. '9'
                              then
                                 Pending.include (Each);
                                 Reached.include (Each);
                              end if;
                           end loop;
                        end if;
                     end;
                  end loop;
               end;
            end;
         end if;

         Unknown.difference (Own);
         Unknown.difference (ahead_of_Headers.Names);
         Unknown.difference (Compiler.own_Names (as_CPP));
         Unknown.difference (Compiler.limit_Names);

         declare
            So_Far : constant Header.Name_Set := Unknown;
         begin
            for Each of So_Far
            loop
               if Each'Length >= 4 and then Each (Each'First .. Each'First + 3) = "SWIG"     -- As swig4ada defines them itself.
               then
                  Unknown.delete (Each);
               end if;
            end loop;
         end;

         Reached.intersection (Unknown);

         if        Unknown.is_Empty
           or else not (is_Elsewhere_Asked or else is_Compared or else not Reached.is_Empty or else is_Defined_Elsewhere (Unknown))
         then
            return;
         end if;

         declare
            Elsewhere : constant Header.Definition_Map := asked_Elsewhere;
            gcc_Own   : constant Header.Name_Set       := Compiler.own_Names (as_CPP);
            of_Gcc    : constant Header.Definition_Map := Compiler.platform_Macros;
            Values    :          Header.Definition_Map;     -- Those which gcc defines after the includes, but its own, but for those of the platform,
            Chosen    :          Header.Name_Set;           -- and of the Unknown, those which it so defines.


            function has_Parameters (Name : in String) return Boolean
            is
               Definition : constant String := (if Values.contains (Name) then Values.Element (Name) else "");
            begin
               return         Definition'Length > Name'Length
                      and then Definition (Definition'First + Name'Length) = '(';
            end has_Parameters;

         begin
            for Each in Elsewhere.Iterate
            loop
               declare
                  Name : constant String := Header.Definition_Maps.Key (Each);
               begin
                  if not gcc_Own.contains (Name) or else of_Gcc.contains (Name)
                  then
                     Values.insert (Name, Header.Definition_Maps.Element (Each));
                  end if;
               end;
            end loop;

            for Each of Unknown
            loop
               if         Values.contains (Each)
                 and then (Each'Length < 10 or else Each (Each'First .. Each'First + 9) /= "__cpp_lib_")          -- Not those of the features of the C++ library,
                 and then (for all Name of Header.with_Bodies ([Each], Values) => not has_Parameters (Name))     -- which may lead swig4ada to what it does not
               then                                                                                                -- parse, nor a macro with parameters, nor one whose
                  Chosen.include (Each);                                                                           -- body names one, as libcudacxx's _CCCL_COMPILER (...).
               end if;
            end loop;

            if Chosen.is_Empty
            then
               return;
            end if;

            add_Line ("// swig4ada reads no header of another library, so these, which the headers test within the braces");
            add_Line ("// of their structures, are defined as the headers of the other libraries define them for gcc.");

            for Each of Header.with_Bodies (Chosen, Values)
            loop
               if not (        Own                   .contains (Each)
                       or else ahead_of_Headers.Names.contains (Each))
               then
                  add_Line (Module.define_Line (Values (Each), Among => Values));
                  note_Defined (Each, Values (Each));
               end if;
            end loop;

            add_Line;
            ahead_of_Headers.Names.union (Header.with_Bodies (Chosen, Values));
         end;
      end add_Members;



      procedure add_Calls
      --
      -- Nor does swig4ada work out a condition which calls a macro of another library with its
      -- arguments, as it takes one which is not defined for false (its warning 202), where gcc
      -- stops at it, so that a header which compiles has it from an include which the draft does
      -- not follow: boost asio's detail/config.hpp chooses epoll by 'LINUX_VERSION_CODE >=
      -- KERNEL_VERSION (2,5,45)', of <linux/version.h>, so swig4ada laid out the data of asio's
      -- select reactor, where g++ has epoll's, and the wrapper's check of the layout of
      -- 'reactive_socket_service_base::base_implementation_type' failed. Where a condition of a
      -- header of the draft calls such a macro (Header.Item.call_Tests), which the headers do not
      -- define, and which may not be defined ahead of them, nor is gcc's own, each name which
      -- such conditions test, and which gcc defines after the includes which the draft does not
      -- follow (asked_Elsewhere), but those of the headers, of gcc and of swig4ada, is defined
      -- ahead of the headers as gcc defines it, with those which its body names; but not one
      -- whose body pastes what swig4ada can not read ('~ ##~'). Only where gcc has been asked of
      -- the macros of the other libraries for the rules above, or where the file of an include
      -- which the draft does not follow has a '#define' of one (is_Defined_Elsewhere), as asio's
      -- <linux/version.h> does, as to ask gcc wherever a condition calls one, as boost's and
      -- TensorFlow's do glibc's __GLIBC_PREREQ, made drafting take 3.5% longer. The includes
      -- which gcc makes as it defines a macro itself are among them (unfollowed_Includes), as
      -- asio's <linux/version.h> is made where gcc defines __linux__, and where gcc, asked of the
      -- others, does not define a macro which is so called, it is asked again with them.
      --
      is
         Own     : Header.Name_Set;     -- Those which the headers define,
         Called  : Header.Name_Set;     -- and the macros of other libraries which their conditions call,
         Unknown : Header.Name_Set;     -- and the names which those conditions test.
      begin
         for Each of Ordered
         loop
            Own.union (the_Headers (Each).Macros);
         end loop;

         for Each of Ordered
         loop
            for Cursor in the_Headers (Each).call_Tests.Iterate
            loop
               declare
                  Called_Name : constant String := Header.Names_Maps.Key (Cursor);
               begin
                  if not (        Own                          .contains (Called_Name)
                          or else ahead_of_Headers.Names       .contains (Called_Name)
                          or else Compiler.own_Names (as_CPP).contains (Called_Name))
                  then
                     Called .include (Called_Name);
                     Unknown.union   (Header.Names_of (to_String (Header.Names_Maps.Element (Cursor))));
                  end if;
               end;
            end loop;
         end loop;

         Unknown.difference (Own);
         Unknown.difference (ahead_of_Headers.Names);
         Unknown.difference (Compiler.own_Names (as_CPP));
         Unknown.difference (Compiler.limit_Names);

         declare
            So_Far : constant Header.Name_Set := Unknown;
         begin
            for Each of So_Far
            loop
               if Each'Length >= 4 and then Each (Each'First .. Each'First + 3) = "SWIG"     -- As swig4ada defines them itself.
               then
                  Unknown.delete (Each);
               end if;
            end loop;
         end;

         if        Unknown.is_Empty
           or else not (is_Elsewhere_Asked or else is_Defined_Elsewhere (Unknown, by_Gcc_too => True))
         then
            return;
         end if;

         declare
            use ada.Strings.fixed;


            function Asked return Header.Definition_Map
            --
            -- What gcc defines after the includes which the draft does not follow, and where it
            -- does not define a macro called so, after those which it makes itself too, as asio's
            -- <linux/version.h>, asked again.
            --
            is
               Usual : constant Header.Definition_Map := asked_Elsewhere;
               Made  : constant Filenames.Vector      := unfollowed_Includes (by_Gcc_too => True);
            begin
               if         (for some Each of Called => not Usual.contains (Each))
                 and then Natural (Made.Length) > Natural (unfollowed_Includes.Length)
               then
                  return Compiler.included_Macros (Made, as_CPP, Options, Undoing => undoing_Includes);
               end if;

               return Usual;
            end Asked;


            Elsewhere : constant Header.Definition_Map := Asked;
            Chosen    :          Header.Name_Set;     -- Of the Unknown, those which gcc so defines.
            Named     :          Header.Name_Set;     -- And those which their bodies name.


            function is_Readable (Definition : in String) return Boolean
            --
            -- Whether swig4ada reads the Definition, as it stops at one which pastes what can not
            -- be pasted ('_CCCL_PP_DEC_IMPL_TAG0 ~ ##~').
            --
            is
               Paste : Natural := Index (Definition, "##");
               Next  : Natural;
            begin
               while Paste /= 0
               loop
                  Next := Index_non_Blank (Definition, From => Paste + 2);

                  if         Next /= 0
                    and then not (ada.Characters.handling.is_Alphanumeric (Definition (Next)) or else Definition (Next) = '_')
                  then
                     return False;
                  end if;

                  Paste := Index (Definition, "##", From => Paste + 2);
               end loop;

               return True;
            end is_Readable;

         begin
            for Each of Unknown
            loop
               if         Elsewhere.contains (Each)
                 and then (for all Name of Header.with_Bodies ([Each], Elsewhere) => is_Readable (Elsewhere (Name)))
               then
                  Chosen.include (Each);
               end if;
            end loop;

            for Each of Header.with_Bodies (Chosen, Elsewhere)
            loop
               if not (        Own                   .contains (Each)
                       or else ahead_of_Headers.Names.contains (Each)
                       or else Compiler.own_Names (as_CPP).contains (Each))
               then
                  Named.include (Each);
               end if;
            end loop;

            if Named.is_Empty
            then
               return;
            end if;

            add_Line ("// swig4ada reads no header of the system nor of another library, so these, which the conditions of");
            add_Line ("// the headers test where they call a macro of one, are defined as gcc defines them.");

            for Each of Named
            loop
               add_Line (Module.define_Line (Elsewhere (Each), Among => Elsewhere));
               note_Defined (Each, Elsewhere (Each));
            end loop;

            add_Line;
            ahead_of_Headers.Names.union (Named);
         end;
      end add_Calls;

   begin
      for Each of Headers
      loop
         add (absolute (Each), To => All_Chosen);
      end loop;

      Sorting.sort (All_Chosen);     -- So the draft is the same, in whatever order they were chosen.

      for Each of All_Chosen
      loop
         if not (for some Module of Modules => Module.Bound.contains (Each))
         then
            Chosen.append (Each);
         end if;
      end loop;

      if Chosen.is_Empty
      then
         raise nothing_to_Bind with "The imported modules already bind every header which was chosen.";
      end if;

      for Each of All_Chosen
      loop
         load (Each);

         declare
            Root : constant String := shown_Root (Each, the_Headers (Each));
         begin
            if Root /= ""
            then
               add (Root, To => Roots);
            end if;
         end;
      end loop;

      for Each of All_Chosen
      loop
         if not (for some Root of Roots => is_Within (Each, Folder => Root))
         then
            add (beside_Root (Each), To => Roots);
         end if;
      end loop;

      order;
      find_own_Errors;     -- Ahead of the rest, which read the headers with the macros which may be defined ahead of them.
      find_Missing;
      find_Includers;
      find_Umbrellas;
      find_Hidden;

      the_Libraries := to_unbounded_String (Libraries);     -- Ahead of the code, which undefines the macros of the Hidden which they export.

      add_Line ("%module " & library_Name & "_c");     -- As a class of the library may well have the name itself.
      add_Line;
      add_Line ("%{");

      declare
         use ada.Strings.fixed;

         Width : Natural := 0;     -- Of the longest line of the Added, which their comments are put after.


         function Listed (Names : in Header.Name_Set) return String     -- As 'A, B and C', or 'A, B, C, D and 2 more'.
         is
            Result : unbounded_String;
            Count  : Natural := 0;
         begin
            for Each of Names
            loop
               Count := Count + 1;

               if Count = 5 and then Natural (Names.Length) > 5
               then
                  return to_String (Result) & " and" & Natural'Image (Natural (Names.Length) - 4) & " more";
               end if;

               append (Result, (if    Count = 1                      then ""
                                elsif Count = Natural (Names.Length) then " and "
                                else                                      ", ") & Each);
            end loop;

            return to_String (Result);
         end Listed;

      begin
         declare
            Longest : Natural := 0;     -- Of the Umbrellas, which their comments are put after.
            Wrote   : Filenames.Vector;
         begin
            for Each of Umbrellas
            loop
               Longest := Natural'Max (Longest, Each'Length);
            end loop;

            -- Each header which defines them, ahead of them, as the headers may use what it includes
            -- ahead of them, as Eigen's src/BVH/*.h use what unsupported/Eigen/BVH includes of
            -- Eigen/Core, and it may undefine them after them, as gtk/gtk.h does. Only where each
            -- header which the code includes is guarded, as the header which defines them may
            -- include it, as NVTX's nvToolsExtSync.h does nvtxDetail/nvtxImplSync_v3.h, which has
            -- no guard, so that the wrapper had its functions twice; and not a header of C++ in a
            -- draft of C, as Eigen's modules.
            --
            if (for all Each of Outer => Header.is_Guarded (text_File.load (Each)))
            then
               for Each of Umbrella_Of
               loop
                  load (Each);

                  if         not Wrote.contains (Each)
                    and then (        is_CPP
                              or else not (        the_Headers (Each).is_CPP
                                           or else ada.Directories.Extension (Each) in "" | "hh" | "hpp" | "hxx" | "h++" | "H"))
                  then
                     Wrote.append (Each);
                     add_Line ("#include " & included_Name (Each) & "     // As the headers use what it includes ahead of them.");
                  end if;
               end loop;
            end if;

            for Each in Umbrellas.iterate
            loop
               declare
                  Definition : constant String := Header.Definition_Maps.Element (Each);
               begin
                  add_Line (  "#define " & Definition & (Longest - Definition'Length + 5) * ' '
                            & "// The headers stop at an #error without it, which "
                            & included_Name (Umbrella_Of (Header.Definition_Maps.Key (Each))) & " defines ahead of including them.");
               end;
            end loop;
         end;

         for Each of Outer
         loop
            if Used_Under.contains (Each)
            then
               Width := Natural'Max (Width, included_Name (Each)'Length);
            end if;
         end loop;

         for Each of Outside
         loop
            Width := Natural'Max (Width, Each'Length + 2);
         end loop;

         for Each of Outside
         loop
            add_Line (  "#include <" & Each & ">" & (Width - Each'Length - 2 + 5) * ' '
                      & "// The others use its " & Listed (Outside_Used (Each)) & " without including it.");
         end loop;

         for Each of Outer
         loop
            if Hosts.contains (Each)
            then
               add_Line (  "#include " & included_Name (Each) & (Width - included_Name (Each)'Length + 5) * ' '
                         & "// " & Listed (Hosts (Each))
                         & (if Natural (Hosts (Each).Length) = 1 then " uses what it includes ahead of it" else " use what it includes ahead of them")
                         & ", without including it.");

            elsif Used_Under.contains (Each)
            then
               add_Line (  "#include " & included_Name (Each) & (Width - included_Name (Each)'Length + 5) * ' '
                         & "// The others use its " & Listed (Used_Under (Each)) & " without including it.");
            else
               add_Line ("#include " & included_Name (Each));
            end if;
         end loop;

         declare
            Names    : Header.Name_Set;     -- Those of the Hidden of the headers which the draft binds,
            Exported : Header.Name_Set;     -- and of them, those which the libraries export, or a macro calls.
         begin
            for Each in Hidden.iterate
            loop
               if not is_Imported (Name_Set_Maps.Key (Each))
               then
                  Names.union (Name_Set_Maps.Element (Each));
               end if;
            end loop;

            if not Names.is_Empty
            then
               declare
                  Files : constant Filenames.Vector := Files_of (to_String (the_Libraries));
               begin
                  for Each of Files
                  loop
                     Exported.union (Exports.Exported (Names, Library => Each));
                  end loop;
               end;

               for Each of Ordered
               loop
                  Exported.union (Header.Name_Sets.intersection (Names, the_Headers (Each).calling_Macros));
               end loop;
            end if;

            if not Exported.is_Empty
            then
               add_Line;
               add_Line ("// The binding calls these functions, which macros of their names hide.");

               for Each of Exported
               loop
                  add_Line ("#undef " & Each);
               end loop;
            end if;
         end;
      end;

      add_Line ("%}");
      add_Line;

      for Each of Modules     -- Before the library files, or the classes of a module which use these lose their layout.
      loop
         add_Line ("%import " & '"' & ada.Directories.simple_Name (to_String (Each.Filename)) & '"');
      end loop;

      if not Modules.is_Empty
      then
         add_Line;
      end if;

      add_library_Files;

      if SWIG_Erring /= ""
      then
         add_Line ("// swig4ada defines SWIG, which the compiler of the wrapper does not, and " & included_Name (to_String (SWIG_Erring)));
         add_Line ("// stops it at an #error where it is defined, so it is to read the headers as the compiler does.");
         add_Line ("#undef SWIG");
         add_Line;
      end if;

      add_Macros;

      if not Umbrellas.is_Empty
      then
         add_Line ("// So too would swig4ada stop at the #error without these, as the code above has them.");

         for Each of Umbrellas
         loop
            add_Line (Module.define_Line (Each));
         end loop;

         add_Line;
      end if;

      choose_Features;     -- Ahead of what is read with the macros which may be defined ahead, as they are of the options.

      ahead_of_Headers := modules_Ahead;                                           -- Those which may be defined ahead of the headers,
      ahead_of_Headers.Names.union (Header.defined_Names (to_String (Text)));     -- and by the draft, as '#define FOO_API'.

      add_Limits;     -- Ahead of the standard and the platform, as an '#error' which it hides does not count for them.
      add_Attributes;     -- Ahead of the rest, as these need not ask gcc.
      add_Declaring;
      add_Called;
      add_Layout;     -- So too.

      if not (for some Each of Modules => ada.Strings.fixed.Index (Image (Each.Options), "-std=") /= 0)     -- Which the draft is given with the other options of its modules.
      then
         choose_Standard;
      end if;

      add_Platform;     -- Under the standard which is chosen.
      add_Clearing;     -- So too, and with the macros of the platform.
      add_Members;
      add_Calls;

      add_Line ("// SWIG does not follow an #include, so each header is named here, after those whose types it uses.");

      if (for some Each of Ordered => is_Imported (Each))
      then
         add_Line ("// An %import gives the types and macros of a header, but does not bind its functions, variables");
         add_Line ("// or constants, which the comment after it counts. Change it to an %include to bind them too.");

         if only_Chosen
         then
            add_Line ("// Each header which was not chosen is imported, as the functions of the chosen alone were asked for.");
         end if;
      end if;

      if (for some Each of Ordered => not Defines (Each).is_Empty)
      then
         add_Line ("// A header which another includes with a macro defined, which it tests or uses, is put between a");
         add_Line ("// #define and an #undef of the macro, so that swig4ada sees of it what a compiler does.");
      end if;

      if is_Compilers
      then
         add_Line ("// swig4ada is given " & to_String (the_Standard) & ", the standard which " & (if as_CPP then "g++" else "gcc")
                   & " compiles the wrapper with, as its own is " & (if as_CPP then "C++98." else "C90."));

      elsif the_Standard /= ""
      then
         add_Line ("// swig4ada is given " & to_String (the_Standard) & ", as the headers stop it at an #error under an earlier standard.");
      end if;

      if (for some Each of Ordered => (for some Name of the_Headers (Each).tested_Names => ahead_of_Headers.Predefined.contains (Name)))
      then
         if of_Compiler
         then
            add_Line ("// swig4ada is given -compiler-macros, which defines gcc's macros of the compiler and of the platform, as the");
            add_Line ("// headers test some of them, with the version of the gcc which compiles the wrapper.");
         else
            add_Line ("// swig4ada is given -platform-macros, which defines gcc's macros of the platform, as the headers test some of them.");
         end if;
      end if;

      if not the_Features.is_Empty
      then
         declare
            Given : unbounded_String;
         begin
            for Each in 1 .. the_Features.last_Index
            loop
               append (Given, (if    Each = 1                      then ""
                               elsif Each = the_Features.last_Index then " and "
                               else                                      ", ")
                              & the_Features (Each) & " (" & feature_Headers (Each) & ")");
            end loop;

            add_Line ("// swig4ada and the compiler of the wrapper are given " & to_String (Given) & ", which the headers");
            add_Line ("// define for the C library, as the wrapper includes its headers ahead of theirs, and it reads them only ahead of its first.");
         end;
      end if;

      add_Line ("//");

      declare
         Width : Natural := 0;                         -- Of the longest line of an '%import', which their comments are put after.
         CPP   : constant Boolean := is_CPP;
         Ahead : Header.Known_Macros := ahead_of_Headers;     -- Those which may be defined ahead of the header.

         Defined : Header.Definition_Map;     -- By the draft, around the latest headers which are given the same (Defines).


         function undone_By (File : in String) return Header.Name_Set
         --
         -- The macros which the File undefines (undoes).
         --
         is
         begin
            if undoes (File, "")
            then
               null;     -- As Undoings has the File now.
            end if;

            return Undoings (File);
         end undone_By;


         function to_closed_At return Header.Place_Maps.Map
         --
         -- Of each macro which an include that the draft does not follow undefines (Left_out), as a
         -- compiler reads it, the place in Ordered of the last header which defines it, or includes
         -- a header which does, after which it may be undefined, as nothing which swig4ada reads
         -- defines it again: boost's function_types/detail/pp_loop.hpp includes aliases_def.hpp,
         -- which defines 'member' and the like, at its start, and aliases_undef.hpp, which undefines
         -- them, at its end, and nothing else of a draft includes aliases_def.hpp, so that 'member'
         -- was still defined at base_from_member.hpp's 'member' (line 128); but each of upb's headers
         -- includes port/def.inc and port/undef.inc around its declarations, which use the macros,
         -- and swig4ada reads port/def.inc once, so the macros are wanted up to its last header.
         --
         is
            Result    : Header.Place_Maps.Map;
            Names     : Header.Name_Set;
            Positions : Header.Place_Maps.Map;
         begin
            for Each of Left_out
            loop
               for File of Each
               loop
                  Names.union (undone_By (File));
               end loop;
            end loop;

            for Each in Ordered.first_Index .. Ordered.last_Index
            loop
               Positions.include (Ordered (Each), Each);
            end loop;

            for Each in Ordered.first_Index .. Ordered.last_Index
            loop
               declare
                  Defining : constant String := Ordered (Each);
                  Last     :          Positive := Each;     -- Of it and those which include it.
               begin
                  if Includers.contains (Defining)
                  then
                     for Includer of Includers (Defining)
                     loop
                        if Positions.contains (Includer)
                        then
                           Last := Positive'Max (Last, Positions (Includer));
                        end if;
                     end loop;
                  end if;

                  for Name of Names
                  loop
                     if the_Headers (Defining).Macros.contains (Name)
                     then
                        if not Result.contains (Name)
                        then
                           Result.insert (Name, Last);
                        else
                           Result.replace (Name, Positive'Max (Result (Name), Last));
                        end if;
                     end if;
                  end loop;
               end;
            end loop;

            return Result;
         end to_closed_At;


         closed_At : constant Header.Place_Maps.Map := (if Left_out.is_Empty then Header.Place_Maps.empty_Map else to_closed_At);
         Closed    :          Header.Name_Set;     -- Those which the draft has undefined so.


         function Opening (Scope : in String) return String
         --
         -- The line which opens the namespaces of the Scope, each apart, as swig4ada may not parse
         -- C++17's 'namespace a::b {': 'namespace clang { namespace diag {' of 'clang::diag'.
         --
         is
            Colons : constant Natural := ada.Strings.fixed.Index (Scope, "::");
         begin
            return "namespace " & (if Colons = 0 then Scope & " {"
                                   else Scope (Scope'First .. Colons - 1) & " { " & Opening (Scope (Colons + 2 .. Scope'Last)));
         end Opening;


         function Closing (Scope : in String) return String
         --
         -- The line which closes them: '} }' of 'clang::diag'.
         --
         is (if ada.Strings.fixed.Index (Scope, "::") = 0 then "}"
             else "} " & Closing (Scope (ada.Strings.fixed.Index (Scope, "::") + 2 .. Scope'Last)));


         procedure undefine
         --
         -- Ends the latest headers which the draft defines macros around. Its '#undef' ends any
         -- definition of the macro, as one of those headers may make, so none is Ahead after it.
         --
         is
         begin
            for Name in Defined.iterate
            loop
               add_Line ("#undef " & Header.Definition_Maps.Key (Name));
               Ahead.Names.exclude (Header.Definition_Maps.Key (Name));
            end loop;
         end undefine;

      begin
         for Each of Ordered
         loop
            if is_Imported (Each)
            then
               Width := Natural'Max (Width, included_Name (Each)'Length);
            end if;
         end loop;

         for Each of Ordered
         loop
            declare
               the_Text    : constant String                 := text_File.load (Each);
               the_Defines : constant Header.Definition_Map := Defines (Each);
            begin
               if not Header.Definition_Maps."=" (the_Defines, Defined)
               then
                  undefine;
                  Defined := the_Defines;

                  for Name in the_Defines.iterate
                  loop
                     add_Line (Module.define_Line (Header.Definition_Maps.Element (Name)));
                     Ahead.Names.include (Header.Definition_Maps.Key (Name));
                  end loop;
               end if;

               if Hidden.contains (Each)     -- swig4ada would come to its declaration of such a function after the macro, where a header ahead defines it,
               then                          -- as tcl.h is ahead of tclDecls.h, which it includes after most of its declarations (is_Late).
                  declare
                     Place : constant Positive := Ordered.find_Index (Each);
                     Names :          Header.Name_Set;
                  begin
                     for Name of Hidden (Each)
                     loop
                        if (for some Other in Ordered.first_Index .. Place - 1 => the_Headers (Ordered (Other)).function_Macros.contains (Name))
                        then
                           Names.include (Name);
                        end if;
                     end loop;

                     if not Names.is_Empty
                     then
                        add_Line ("// A header above defines macros of the names of these functions, which would hide their declarations.");

                        for Name of Names
                        loop
                           add_Line ("#undef " & Name);
                           Ahead.Names.exclude (Name);
                        end loop;
                     end if;
                  end;
               end if;

               if Scoped.contains (Each)     -- As what it declares is of them, as of clang's Attrs.inc, which Attr.h includes within 'namespace clang {'.
               then
                  add_Line (Opening (Scoped (Each)) & "     // As the header which includes it does.");
               end if;

               if is_Imported (Each)
               then
                  declare
                     use ada.Strings.fixed;

                     Name  : constant String := included_Name (Each);
                     Bound : constant String := Declaration.Summary (Declaration.Contents (the_Text, CPP, (if asks_Home (Each, Ahead) then Header.at_Home (Ahead, Each) else Ahead)));
                  begin
                     add_Line (  "%import  " & Name & (Width - Name'Length + 5) * ' '
                               & "// " & (if Bound = "" then "nothing" else Bound));
                  end;

               else
                  add_Line ("%include " & included_Name (Each));
               end if;

               if Scoped.contains (Each)
               then
                  add_Line (Closing (Scoped (Each)));
               end if;

               add_defined (Each, To => Ahead.Names);

               if Undone.contains (Each)     -- As a compiler has them undefined by the includes, which swig4ada does not follow (load).
               then
                  add_Line ("// The header leaves these to an include which undefines them.");

                  for Name of Undone (Each)
                  loop
                     add_Line ("#undef " & Name);
                     Ahead.Names.exclude (Name);
                  end loop;
               end if;

               if Left_out.contains (Each)
               then
                  declare
                     Place : constant Positive := Ordered.find_Index (Each);
                     Names :          Header.Name_Set;
                  begin
                     for File of Left_out (Each)
                     loop
                        for Name of undone_By (File)
                        loop
                           if         closed_At.contains (Name)
                             and then closed_At (Name) <= Place
                             and then not Closed.contains (Name)
                           then
                              Names .include (Name);
                              Closed.include (Name);
                           end if;
                        end loop;
                     end loop;

                     if not Names.is_Empty
                     then
                        add_Line ("// The header undefines these by an include which the draft does not follow.");

                        for Name of Names
                        loop
                           add_Line ("#undef " & Name);
                           Ahead.Names.exclude (Name);
                        end loop;
                     end if;
                  end;
               end if;
            end;
         end loop;

         undefine;
      end;

      if (for some Each of Doubtful => not Ordered.contains (Each))
      then
         add_Line;
         add_Line ("// These are included by the others only on some condition. Move any which are wanted to above.");
         add_Line ("//");

         for Each of Doubtful
         loop
            if not Ordered.contains (Each)
            then
               add_Line ("// %include " & included_Name (Each));
            end if;
         end loop;
      end if;

      Defined := Defined_So_Far;
      Wanted.clear;

      for Each of Passed_over
      loop
         exit when Defined_So_Far.is_Empty;     -- As most drafts define none.

         if not Ordered.contains (to_String (Each.Found))     -- As where another include of it was followed.
         then
            declare
               Needed   : constant Header.Name_Set := Header.needed_Names (Each.Include);
               Named    :          Header.Name_Set := Needed;     -- Those which decide the include,
               Deciding :          Header.Name_Set;               -- and of them, those which the draft so defines.
            begin
               Named.union (Header.Names_of (to_String (Each.Include.value_Condition)));

               for Name of Named
               loop
                  if Defined_So_Far.contains (Name)
                  then
                     Deciding.include (Name);
                  end if;
               end loop;

               if not Deciding.is_Empty     -- Else they can not change it, and is_Likely need not be asked.
               then
                  declare
                     Extra : Header.Definition_Map := Defined_So_Far;
                  begin
                     for Given in Each.Given.iterate
                     loop
                        Extra.include (Header.Definition_Maps.Key (Given), Header.Definition_Maps.Element (Given));
                     end loop;

                     if        (for some Name of Needed => Defined_So_Far.contains (Name))
                       or else is_Likely (Each.Include, Includer => to_String (Each.Includer), Given => Extra)
                     then
                        for Name of Header.with_Bodies (Deciding, Defined_So_Far)
                        loop
                           if Defined_So_Far.contains (Name)
                           then
                              Wanted.include (Name, Defined_So_Far (Name));
                           end if;
                        end loop;
                     end if;
                  end;
               end if;
            end;
         end if;
      end loop;

      return (Name      => to_unbounded_String (library_Name),
              Text      => Text,
              Options   => to_unbounded_String (Options),
              Libraries => the_Libraries);
   end drafted;



   function to_Draft (Headers     : in Filenames.Vector;
                      Modules     : in Module.Vector := [];
                      Named       : in String        := "";
                      only_Chosen : in Boolean       := False) return Item
   is
      Defined : Header.Definition_Map;
      Wanted  : Header.Definition_Map;
      First   : constant Item := drafted (Headers, Modules, Named, only_Chosen, gcc_Ahead => Header.Definition_Maps.empty_Map,
                                                                                Defined   => Defined,
                                                                                Wanted    => Wanted);
   begin
      -- The draft orders the headers ahead of the macros which it defines ahead of them as gcc
      -- defines them, as these are found by the headers ordered, so an include within a part on
      -- one of them is weighed without it, and passed over as doubtful, where swig4ada, which is
      -- given it, reads the part: thrust's async/copy.h includes detail/type_deduction.h, of its
      -- THRUST_RETURNS, within '#if _CCCL_STD_VER >= 2014', of libcudacxx's, which the draft
      -- defines as 2020, as cpp14_required.h is an '#error' without it, and swig4ada stopped at
      -- THRUST_RETURNS. So where they would make such an include likely, the headers are drafted
      -- again with them ahead, and that draft is taken where it defines them alike.
      --
      if Wanted.is_Empty
      then
         return First;
      end if;

      declare
         Defined_Again : Header.Definition_Map;
         Wanted_Again  : Header.Definition_Map;
         Second        : constant Item := drafted (Headers, Modules, Named, only_Chosen, gcc_Ahead => Wanted,
                                                                                        Defined   => Defined_Again,
                                                                                        Wanted    => Wanted_Again);
      begin
         if (for all Each in Wanted.iterate =>          Defined_Again.contains (Header.Definition_Maps.Key (Each))
                                               and then Defined_Again (Header.Definition_Maps.Key (Each)) = Header.Definition_Maps.Element (Each))
         then
            return Second;
         end if;

         return First;
      end;
   end to_Draft;





   function is_Header (Filename : in String) return Boolean
   --
   -- Whether the file is a header of C or C++, by its extension.
   --
   is (ada.Directories.Extension (Filename) in "h" | "hh" | "hpp" | "hxx" | "h++" | "H");



   procedure sort (Filenames_of : in out Filenames.Vector)
   --
   -- Into order, each once.
   --
   is
      package Sorting is new Filenames.Vectors.generic_Sorting;

      Each : Positive := 2;
   begin
      Sorting.sort (Filenames_of);

      while Each <= Filenames_of.last_Index
      loop
         if Filenames_of (Each) = Filenames_of (Each - 1)
         then   Filenames_of.delete (Each);
         else   Each := Each + 1;
         end if;
      end loop;
   end sort;



   procedure add_Headers (Folder  : in     String;
                          To      : in out Filenames.Vector;
                          Depth   : in     Natural;
                          Skipped : in     Header.Name_Set := Header.Name_Sets.empty_Set)
   --
   -- Those of the Folder, and of those below it, to Depth down, as a folder may be a link to
   -- one above it, but for those Skipped and those named 'private', which no header of the
   -- library is to include, as Qt's 'QtCore/6.8.1/QtCore/private'. A folder which can not be
   -- read has none.
   --
   is
      use ada.Directories;

      Search : Search_Type;
      Item   : Directory_Entry_Type;
      Below  : Filenames.Vector;
   begin
      start_Search (Search, Folder, Pattern => "", Filter => [Ordinary_File | Directory => True,   others => False]);

      while more_Entries (Search)
      loop
         get_next_Entry (Search, Item);

         declare
            Name : constant String := simple_Name (Item);
         begin
            if Kind (Item) = Directory
            then
               if         Name /= "."
                 and then Name /= ".."
                 and then Name /= "private"
                 and then not Skipped.contains (Folder & '/' & Name)
               then
                  Below.append (Folder & '/' & Name);
               end if;

            elsif is_Header (Name)
            then
               To.append (Folder & '/' & Name);
            end if;
         end;
      end loop;

      end_Search (Search);

      if Depth > 0
      then
         for Each of Below
         loop
            add_Headers (Each, To, Depth - 1, Skipped);
         end loop;
      end if;

   exception
      when ada.IO_Exceptions.Name_Error
         | ada.IO_Exceptions.Use_Error =>
         null;
   end add_Headers;



   function key_Of (Name : in String) return String
   --
   -- The Name less case, any 'lib' ahead, any version after a '-' ('xml' of 'libxml-2.0'), and
   -- any other '-' or '_' ('xcbicccm' of 'xcb-icccm', as of 'xcb/xcb_icccm.h'; 'xercesc' of
   -- 'xerces-c', as of 'xercesc/').
   --
   is
      Lower  : constant String   := ada.Characters.handling.to_Lower (Name);
      First  :          Positive := Lower'First;
      Last   :          Natural  := ada.Strings.fixed.Index (Lower, "-", Going => ada.Strings.Backward);
      Result :          unbounded_String;
   begin
      if         Lower'Length > 3
        and then Lower (First .. First + 2) = "lib"
      then
         First := First + 3;
      end if;

      if         Last > First
        and then Last < Lower'Last
        and then (for all Each of Lower (Last + 1 .. Lower'Last) => Each in '0' .. '9' | '.')
      then
         Last := Last - 1;
      else
         Last := Lower'Last;
      end if;

      for Each of Lower (First .. Last)
      loop
         if Each not in '-' | '_'
         then
            append (Result, Each);
         end if;
      end loop;

      return to_String (Result);
   end key_Of;



   function headers_Named (Name : in String;   Folders : in Filenames.Vector) return Filenames.Vector
   is
      subtype Depth_Range is Positive range 1 .. 3;

      Key    : constant String := key_Of (Name);
      Found  : array (Depth_Range) of Filenames.Vector;     -- Those of each depth, of a header or of its folder,
      Deep   : array (Depth_Range) of Filenames.Vector;     -- of the folders below a folder of the name which has no headers of its own,
      Begun  : array (Depth_Range) of Filenames.Vector;     -- of a header whose name but begins with the Key,
      Within : array (Depth_Range) of Filenames.Vector;     -- and of a header or folder whose name but begins the Key.


      function begins (Text : in String;   With_Text : in String) return Boolean
      --
      -- Whether the Text begins with the With_Text, of 3 letters at least, and has more.
      --
      is (        With_Text'Length >= 3
          and then Text'Length > With_Text'Length
          and then Text (Text'First .. Text'First + With_Text'Length - 1) = With_Text);


      procedure visit (Folder : in String;   Depth : in Positive)
      --
      -- The entries of the Folder are at the Depth.
      --
      is
         use ada.Directories;

         Search : Search_Type;
         Item   : Directory_Entry_Type;
         Below  : Filenames.Vector;
      begin
         start_Search (Search, Folder, Pattern => "", Filter => [Ordinary_File | Directory => True,   others => False]);

         while more_Entries (Search)
         loop
            get_next_Entry (Search, Item);

            declare
               Entry_Name : constant String := simple_Name (Item);
            begin
               if Kind (Item) = Directory
               then
                  if Entry_Name /= "." and then Entry_Name /= ".."
                  then
                     if Depth <= 2
                     then
                        if key_Of (Entry_Name) = Key
                        then
                           declare
                              Its : Filenames.Vector;
                           begin
                              add_Headers (Folder & '/' & Entry_Name, To => Its, Depth => 0);

                              if Its.is_Empty     -- As xerces-c's xercesc, all of whose headers are in its folders (dom, sax, util).
                              then
                                 add_Headers (Folder & '/' & Entry_Name, To => Deep (Depth), Depth => 8);
                              else
                                 Found (Depth).append_Vector (Its);
                              end if;
                           end;

                        elsif     key_Of (Entry_Name)'Length >= 4
                          and then begins (Key, With_Text => key_Of (Entry_Name))
                        then
                           add_Headers (Folder & '/' & Entry_Name, To => Within (Depth), Depth => 0);
                        end if;
                     end if;

                     if Depth < 3
                     then
                        Below.append (Folder & '/' & Entry_Name);
                     end if;
                  end if;

               elsif is_Header (Entry_Name)
               then
                  declare
                     its_Key : constant String := key_Of (base_Name (Entry_Name));
                  begin
                     if its_Key = Key
                     then
                        Found (Depth).append (Folder & '/' & Entry_Name);

                     elsif begins (its_Key, With_Text => Key)
                     then
                        Begun (Depth).append (Folder & '/' & Entry_Name);

                     elsif     its_Key'Length >= 4
                       and then begins (Key, With_Text => its_Key)
                     then
                        Within (Depth).append (Folder & '/' & Entry_Name);
                     end if;
                  end;
               end if;
            end;
         end loop;

         end_Search (Search);

         for Each of Below
         loop
            visit (Each, Depth + 1);
         end loop;

      exception
         when ada.IO_Exceptions.Name_Error
            | ada.IO_Exceptions.Use_Error =>
            null;
      end visit;

   begin
      if Key /= ""
      then
         for Each of Folders
         loop
            visit (Each, Depth => 1);
         end loop;
      end if;

      for Depth in Depth_Range     -- Those nearest the top, as one deeper is another library's, as botan's 'botan/zlib.h'.
      loop
         if not Found (Depth).is_Empty
         then
            sort (Found (Depth));     -- As 'curl/curl.h' is both of the name and in a folder of it.
            return Found (Depth);

         elsif not Deep (Depth).is_Empty     -- Only where none other is of the name, as openssl's 'openssl-1.1/openssl/*.h' are of another version.
         then
            sort (Deep (Depth));
            return Deep (Depth);

         elsif not Begun (Depth).is_Empty
         then
            sort (Begun (Depth));
            return Begun (Depth);

         elsif not Within (Depth).is_Empty
         then
            sort (Within (Depth));
            return Within (Depth);
         end if;
      end loop;

      return Filenames.Vectors.empty_Vector;
   end headers_Named;



   function include_Names (Text : in String;   Quoted_Only : in Boolean := False) return Filenames.Vector
   --
   -- The names which the '#include' lines of the Text include, in any part, as one which is
   -- only for gcc, as curl.h's of typecheck-gcc.h, is still a part of the library, though
   -- Header.Includes leaves it out, as swig4ada does not see it; but those in brackets where
   -- Quoted_Only.
   --
   is
      Result : Filenames.Vector;
      Each   : Natural := Text'First;


      procedure skip_Blanks
      is
      begin
         while     Each <= Text'Last
           and then Text (Each) in ' ' | ada.Characters.latin_1.HT
         loop
            Each := Each + 1;
         end loop;
      end skip_Blanks;

   begin
      while Each <= Text'Last
      loop
         skip_Blanks;

         if         Each <= Text'Last
           and then Text (Each) = '#'
         then
            Each := Each + 1;
            skip_Blanks;

            if         Each + 6 <= Text'Last
              and then Text (Each .. Each + 6) = "include"
            then
               Each := Each + 7;
               skip_Blanks;

               if         Each <= Text'Last
                 and then Text (Each) in '<' | '"'
               then
                  declare
                     Close : constant Character := (if Text (Each) = '<' then '>' else '"');
                     First : constant Positive  := Each + 1;
                  begin
                     Each := First;

                     while     Each <= Text'Last
                       and then Text (Each) not in Close | ada.Characters.latin_1.LF
                     loop
                        Each := Each + 1;
                     end loop;

                     if         Each <= Text'Last
                       and then Text (Each) = Close
                       and then Each > First
                       and then (Close = '"' or else not Quoted_Only)
                     then
                        Result.append (Text (First .. Each - 1));
                     end if;
                  end;
               end if;
            end if;
         end if;

         while     Each <= Text'Last     -- To the next line.
           and then Text (Each) /= ada.Characters.latin_1.LF
         loop
            Each := Each + 1;
         end loop;

         Each := Each + 1;
      end loop;

      return Result;
   end include_Names;



   package Include_Maps is new ada.Containers.indefinite_ordered_Maps (String, Filenames.Vector, "=" => Filenames.Vectors."=");


   function includes_Of (Files : in Filenames.Vector;   Folders : in Filenames.Vector) return Include_Maps.Map
   --
   -- Of each of the Files, by its absolute name, those of them which it includes, from its own
   -- folder, one above it, or one of the Folders (gio-2.0's headers are found by name in
   -- glib-2.0/gio, and include <gio/giotypes.h>).
   --
   is
      Known  : Header.Name_Set;
      Result : Include_Maps.Map;
   begin
      for Each of Files
      loop
         Known.include (Filenames.absolute (Each));
      end loop;

      for Each of Known
      loop
         declare
            Places : Filenames.Vector;     -- Its own folder first, then those above it, then the Folders.
            Found  : Filenames.Vector;
            Names  : Filenames.Vector;
            Folder : unbounded_String := to_unbounded_String (ada.Directories.containing_Directory (Each));
         begin
            while Folder /= "/"
            loop
               Places.append (to_String (Folder));
               Folder := to_unbounded_String (ada.Directories.containing_Directory (to_String (Folder)));
            end loop;

            Places.append (Folders);

            begin
               Names := include_Names (text_File.load (Each));
            exception
               when ada.IO_Exceptions.Name_Error
                  | ada.IO_Exceptions.Use_Error =>
                  null;     -- One which can not be read includes nothing.
            end;

            for Name of Names
            loop
               for Place of Places
               loop
                  declare
                     Path : constant String := Filenames.absolute (Place & '/' & Name);
                  begin
                     if Known.contains (Path)
                     then
                        if Path /= Each
                        then
                           Filenames.add (Path, To => Found);
                        end if;

                        exit;
                     end if;
                  end;
               end loop;
            end loop;

            Result.insert (Each, Found);
         end;
      end loop;

      return Result;
   end includes_Of;



   function tops_Of (Includes : in Include_Maps.Map;   Ignored : in Header.Name_Set) return Filenames.Vector
   --
   -- Those of the headers of the Includes which none of the others includes, but those
   -- Ignored, whose includes do not count, and which are not among them either, in order; of
   -- those which include each other and none of the rest, that which leads to the most of them.
   --
   is
      Included : Header.Name_Set;     -- Those which another includes,
      Reached  : Header.Name_Set;     -- and those which those of the Result lead to.
      Result   : Filenames.Vector;


      procedure reach (File : in String;   Seen : in out Header.Name_Set)
      is
      begin
         if         not Reached.contains (File)
           and then not Seen   .contains (File)
           and then not Ignored.contains (File)
         then
            Seen.insert (File);

            declare
               Its : constant Filenames.Vector := Includes (File);     -- Named, as a loop over a function's result loses its elements.
            begin
               for Each of Its
               loop
                  reach (Each, Seen);
               end loop;
            end;
         end if;
      end reach;


      procedure take (File : in String)
      is
         Seen : Header.Name_Set;
      begin
         Result.append (File);
         reach (File, Seen);
         Reached.union (Seen);
      end take;

   begin
      for Each in Includes.iterate     -- Those which but the Ignored include are so taken at once, rather than one at a time below, at a cost of the square of them.
      loop
         if not Ignored.contains (Include_Maps.Key (Each))
         then
            for File of Include_Maps.Element (Each)
            loop
               Included.include (File);
            end loop;
         end if;
      end loop;

      for Each in Includes.iterate
      loop
         if         not Included.contains (Include_Maps.Key (Each))
           and then not Ignored .contains (Include_Maps.Key (Each))
         then
            take (Include_Maps.Key (Each));
         end if;
      end loop;

      loop     -- Those which include each other.
         declare
            Best : unbounded_String;
            Most : Natural := 0;
         begin
            for Each in Includes.iterate
            loop
               declare
                  Seen : Header.Name_Set;
               begin
                  reach (Include_Maps.Key (Each), Seen);

                  if Natural (Seen.Length) > Most
                  then
                     Best := to_unbounded_String (Include_Maps.Key (Each));
                     Most := Natural (Seen.Length);
                  end if;
               end;
            end loop;

            exit when Most = 0;
            take (to_String (Best));
         end;
      end loop;

      sort (Result);
      return Result;
   end tops_Of;



   function own_Libraries (Package_Name : in String) return Filenames.Vector
   --
   -- The files of the libraries of the package less those of the packages which it requires,
   -- as SDL2_image's gives libSDL2 too, which exports what SDL2's headers beside its own
   -- declare; else all of them, as of a package which but requires others.
   --
   is
      All_Files : constant Filenames.Vector := Files_of (pkg_Config.Libraries_of (Package_Name));
      Required  : constant Filenames.Vector := pkg_Config.Requirements (Package_Name);
      Result    :          Filenames.Vector := All_Files;
   begin
      for Each of Required
      loop
         declare
            Theirs : constant Filenames.Vector := Files_of (pkg_Config.Libraries_of (Each));
         begin
            for File of Theirs
            loop
               declare
                  Place : constant Natural := Result.find_Index (File);
               begin
                  if Place /= Filenames.Vectors.no_Index
                  then
                     Result.delete (Place);
                  end if;
               end;
            end loop;
         end;
      end loop;

      return (if Result.is_Empty then All_Files else Result);
   end own_Libraries;



   function package_Headers (Package_Name : in String;
                             Named_In     : in Filenames.Vector := Filenames.system_Folders) return Filenames.Vector
   is
      package Boolean_Maps is new ada.Containers.indefinite_ordered_Maps (String, Boolean);

      Folders       : constant Filenames.Vector := pkg_Config.own_Folders_of (Package_Name);
      Packaged      : constant Filenames.Vector := pkg_Config.packaged_Folders;
      other_Folders :          Header.Name_Set;     -- The own folders of other packages, as Qt6Core's /usr/include/qt6 has Qt6Gui's QtGui.
      Files         :          Filenames.Vector;
      Exported      :          Header.Name_Set;     -- What the package's libraries export,
      last_Parts    :          Header.Name_Set;     -- the last parts of those with scopes, as 'open' of 'QBuffer::open',
      outer_Less    :          Header.Name_Set;     -- and those less outer scopes, but one, as 'QName::getPrefix' of 'xercesc_3_3::QName::getPrefix'.
      Served        :          Boolean_Maps.Map;    -- Whether the libraries serve each header read,
      Declaring     :          Boolean_Maps.Map;    -- and whether it declares functions or variables, where that is known.
      Ignored       :          Header.Name_Set;     -- The headers which are not the package's.


      function Declared_in (Text : in String) return Natural
      --
      -- How many functions and variables the Text declares, as swig4ada sees them, and those
      -- which a macro declares.
      --
      is
         use Declaration;

         Its : constant Content := Contents (Text, is_CPP => False);
      begin
         return   Natural (Its.Names (Functions).Length)
                + Natural (Its.Names (Variables).Length)
                + Its.by_Macros;
      end Declared_in;


      procedure read (File : in String)
      --
      -- Whether the header serves, where it has not been read, and whether it declares, where
      -- that has been read to tell it. Its declarations are read for their scopes, as of the
      -- members of classes, which Contents passes over, only where it has the last part of a
      -- name with scopes which the libraries export, as that takes as long as Contents, and is
      -- of no use to a library of C. Contents is read only where some of its words are
      -- exported, as else it can not serve: one which does not serve is asked whether it
      -- declares only where it includes more than one of the package's headers (is_Kept). So
      -- the headers of bullet_robotics, 1,255 of whose 1,322 are judged, take 3.8 s to choose
      -- rather than 9.5.
      --
      is
      begin
         if not Served.contains (File)
         then
            declare
               Text   : constant String          := text_File.load (File);
               Words  : constant Header.Name_Set := words_Of (Text);
               Count  : Natural := 0;          -- Of the Words which the libraries export,
               Scoped : Boolean := False;      -- and whether they export a name with scopes which it declares.
            begin
               for Each of Words
               loop
                  if Exported.contains (Each)
                  then
                     Count := Count + 1;
                  end if;

                  Scoped := Scoped or else last_Parts.contains (Each);
               end loop;

               if Scoped
               then
                  declare
                     Names : constant Header.Name_Set := Declaration.declared_Names (Declaration.Uses (Text), Plain => "");
                  begin
                     Scoped := (for some Each of Names =>         ada.Strings.fixed.Index (Each, "::") > 0
                                                          and then (Exported.contains (Each) or else outer_Less.contains (Each)));
                  end;
               end if;

               if Scoped
               then
                  Served.insert (File, True);

               elsif Count = 0
               then
                  Served.insert (File, False);

               else
                  declare
                     Declared : constant Natural := Declared_in (Text);
                  begin
                     Declaring.insert (File, Declared > 0);
                     Served   .insert (File, Declared > 0 and then Count * 2 >= Declared);
                  end;
               end if;
            end;
         end if;

      exception
         when ada.IO_Exceptions.Name_Error
            | ada.IO_Exceptions.Use_Error =>
            Served   .insert (File, False);
            Declaring.insert (File, False);
      end read;


      function is_Declaring (File : in String) return Boolean
      is
      begin
         read (File);

         if not Declaring.contains (File)
         then
            Declaring.insert (File, Declared_in (text_File.load (File)) > 0);
         end if;

         return Declaring (File);
      end is_Declaring;


      function serves (File : in String) return Boolean
      --
      -- Whether the libraries export as many names which the header has outside comments as
      -- half at least of the functions and variables which it declares, as swig4ada sees them,
      -- and those which a macro declares, as png's 'PNG_EXPORT (...)' (its words, as gmp
      -- renames mpz_add to the __gmpz_add which libgmp exports by a macro; xcb-util's
      -- xcb_bitops.h defines eight inline functions, of which libxcb exports xcb_popcount,
      -- SDL_image.h names SDL_SetError of libSDL2, and gio's gioscheduler.h, of four
      -- functions, names g_main_context_invoke of libglib), or a member of a class of it or a
      -- name in a namespace ('QBuffer::open').
      --
      is
      begin
         read (File);
         return Served (File);
      end serves;

   begin
      if not pkg_Config.all_Packages.contains (Package_Name)
      then
         return Filenames.Vectors.empty_Vector;
      end if;

      if Folders.is_Empty
      then
         Files := headers_Named (Package_Name, Named_In);

         for Each in Files.first_Index .. Files.last_Index     -- To be compared with those which they include.
         loop
            Files.replace_Element (Each, Filenames.absolute (Files (Each)));
         end loop;

         -- With those which they include by a quoted name, from their own folder or one below
         -- it, as z3.h does z3_api.h, which declares what it but includes, and so on.
         --
         declare
            Each : Positive := 1;
         begin
            while Each <= Files.last_Index
            loop
               declare
                  Folder : constant String           := ada.Directories.containing_Directory (Files (Each));
                  Names  :          Filenames.Vector;
               begin
                  begin
                     Names := include_Names (text_File.load (Files (Each)), Quoted_Only => True);
                  exception
                     when ada.IO_Exceptions.Name_Error
                        | ada.IO_Exceptions.Use_Error =>
                        null;
                  end;

                  for Name of Names
                  loop
                     declare
                        Path : constant String := Filenames.absolute (Folder & '/' & Name);
                     begin
                        if         Filenames.is_Within (Path, Folder => Folder)
                          and then ada.Directories.Exists (Path)
                          and then not Files.contains (Path)
                        then
                           Files.append (Path);
                        end if;
                     end;
                  end loop;
               end;

               Each := Each + 1;
            end loop;
         end;
      else
         for Each of Packaged
         loop
            if not Folders.contains (Each)
            then
               other_Folders.include (Each);
            end if;
         end loop;

         for Each of Folders     -- One which has another of them is but for its own headers, as Qt6Widgets' /usr/include/qt6 has QtWidgets,
         loop                   -- and the folders of Qt's modules which have no package.
            add_Headers (Each, To      => Files,
                               Depth   => (if (for some Other of Folders => Filenames.is_Within (Other, Folder => Each)) then 0 else 8),
                               Skipped => other_Folders);
         end loop;

         sort (Files);     -- As one folder may be within another.
      end if;

      declare
         Includes  : constant Include_Maps.Map := includes_Of (Files, (if Folders.is_Empty then Named_In else Folders));
         Libraries : constant Filenames.Vector := own_Libraries (Package_Name);
         Tops      :          Filenames.Vector;


         Judged : Boolean_Maps.Map;     -- Whether each header judged so far is kept,
         Judging : Header.Name_Set;     -- and those being judged, as headers may include each other.


         function is_Kept (File : in String) return Boolean
         --
         -- One which the libraries serve is kept, else one which declares functions or
         -- variables is not; one which declares none, as gtkx.h, which but includes others, or
         -- lzma.h, which has types too, is kept where it includes more than one of the
         -- package's headers, most of which are kept, as SDL_test.h includes SDL.h, which is
         -- kept, and a dozen headers of libSDL2_test, which libSDL2 does not have, and an
         -- umbrella of one header adds nothing to it (SDL_types.h of SDL_stdinc.h). One being
         -- judged, which it leads back to, is not kept.
         --
         is
            Kept : Boolean;
         begin
            if        Ignored.contains (File)
              or else Judging.contains (File)
            then
               return False;

            elsif Judged.contains (File)
            then
               return Judged (File);

            elsif serves (File)
            then
               Kept := True;

            else
               declare
                  Its   : constant Filenames.Vector := Includes (File);     -- Named, as a loop over a function's result loses its elements.
                  Count : Natural := 0;     -- Of those which are not Ignored,
                  Most  : Natural := 0;     -- and of those which are kept.
               begin
                  for Each of Its
                  loop
                     if not Ignored.contains (Each)
                     then
                        Count := Count + 1;
                     end if;
                  end loop;

                  if        Count <= 1     -- Whether it declares or not, so that it need not be read for that.
                    or else is_Declaring (File)
                  then
                     Kept := False;

                  else
                     Judging.insert (File);

                     for Each of Its
                     loop
                        if         not Ignored.contains (Each)
                          and then is_Kept (Each)
                        then
                           Most := Most + 1;
                        end if;
                     end loop;

                     Judging.delete (File);
                     Kept := Most * 2 > Count;
                  end if;
               end;
            end if;

            Judged.insert (File, Kept);
            return Kept;
         end is_Kept;

      begin
         for Each of Libraries
         loop
            Exported.union (Exports.Names_of (Each));
         end loop;

         for Each of Exported
         loop
            declare
               Scope : constant Natural := ada.Strings.fixed.Index (Each, "::", Going => ada.Strings.Backward);
            begin
               if Scope /= 0
               then
                  last_Parts.include (Each (Scope + 2 .. Each'Last));     -- A word, as Exports gives a name only as far as it is of words.
               end if;
            end;

            declare
               Scope : Natural := ada.Strings.fixed.Index (Each, "::");
            begin
               while Scope /= 0
               loop
                  declare
                     Rest : constant String := Each (Scope + 2 .. Each'Last);
                  begin
                     exit when ada.Strings.fixed.Index (Rest, "::") = 0;

                     outer_Less.include (Rest);
                     Scope := ada.Strings.fixed.Index (Each, "::", From => Scope + 2);
                  end;
               end loop;
            end;
         end loop;

         Tops := tops_Of (Includes, Ignored);

         if Exported.is_Empty     -- As of a library of headers alone.
         then
            return Tops;
         end if;

         loop
            declare
               Dropped : Boolean := False;
            begin
               Judged.clear;     -- As those Ignored are not counted.

               for Each of Tops
               loop
                  if not is_Kept (Each)
                  then
                     Ignored.include (Each);
                     Dropped := True;
                  end if;
               end loop;

               exit when not Dropped;
               Tops := tops_Of (Includes, Ignored);     -- As one which only those dropped include is one now.
            end;
         end loop;

         return Tops;     -- None where the libraries serve none of them, as they are another library's, found by a name which is near.
      end;
   end package_Headers;



   function package_Draft (Package_Name : in String;
                           Headers      : in Filenames.Vector;
                           Modules      : in Module.Vector := [];
                           only_Chosen  : in Boolean       := False) return Item
   is
      Dash : constant Natural := ada.Strings.fixed.Index (Package_Name, "-", Going => ada.Strings.Backward);
   begin
      if Headers.is_Empty
      then
         raise nothing_to_Bind with (if pkg_Config.all_Packages.contains (Package_Name)
                                     then "No headers of the package '" & Package_Name & "' were found which its own libraries serve."
                                     else "pkg-config knows of no package '" & Package_Name & "'.");
      end if;

      return Result : Item := to_Draft (Headers, Modules,
                                        Named => (if         Dash > Package_Name'First
                                                    and then Dash < Package_Name'Last
                                                    and then (for all Each of Package_Name (Dash + 1 .. Package_Name'Last) => Each in '0' .. '9' | '.')
                                                  then Package_Name (Package_Name'First .. Dash - 1)     -- Less its version.
                                                  else Package_Name),
                                        only_Chosen => only_Chosen)
      do
         if Result.Libraries = ""     -- As where its headers declare its functions by a macro which hides them from the rule.
         then
            Result.Libraries := to_unbounded_String (pkg_Config.Libraries_of (Package_Name));
         end if;
      end return;
   end package_Draft;


end swig4ada_GUI.Draft;
