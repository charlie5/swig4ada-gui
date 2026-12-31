with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,

     ada.Containers.indefinite_ordered_Maps;


package swig4ada_GUI.Exports
--
-- What a shared library exports, as its dynamic symbols tell it.
--
is

   function Exported (Names : in Header.Name_Set;   Library : in String) return Header.Name_Set;
   --
   -- Those of the Names, of functions and variables, which the shared Library (an ELF file of
   -- 64 bits, or a script of the linker which names one, as libm.so is) defines and exports, by
   -- their plain names (plain_Name). None where it can not be read, nor where it has more than
   -- 100,000 symbols, as TensorFlow's libraries have up to 539,000, which take 0.5 s to read in
   -- the debug mode. Its symbols are read from the file, not by 'nm', which takes 4 s to tell
   -- the 369,000 of libtensorflow_cc.so.


   function Names_of (Library : in String) return Header.Name_Set;
   --
   -- All those which the Library exports, alike.


   package Count_Maps is new ada.Containers.indefinite_ordered_Maps (String, Positive);

   function Exporters (Names : in Header.Name_Set;   Folders : in Filenames.Vector) return Count_Maps.Map;
   --
   -- Each shared library of the Folders, and of the folders within them, which exports any of
   -- the Names, alike, with how many of them: each file named 'lib*.so' once, by the shortest
   -- of its names, as /usr/lib/libtcl.so is a link to libtcl8.6.so. What they export is read
   -- once, and again where the Folders, or their times, change, into an index of the hashes of
   -- the names, as to read the 5,600 libraries of /usr/lib and its folders takes 1 s.


   function archived_Names (Archive : in String) return Header.Name_Set;
   --
   -- Those which the static library Archive (of GNU's 'ar') defines, by their plain names, as
   -- its index of symbols tells them, read from the file, which is kept by its time. None where
   -- it has no such index, or can not be read.

   function Archivers (Names : in Header.Name_Set;   Folders : in Filenames.Vector) return Count_Maps.Map;
   --
   -- Each static library of the Folders ('lib*.a'), not of the folders within them, as '-l'
   -- does not look there, which defines any of the Names, by its full name, with how many of
   -- them: /usr/lib/libupb.a, which alone defines upb's _upb_UnreachableFailure. But not one
   -- beside which is a shared library of its name, which '-l' takes in its place.


   function Needed (Library : in String) return Filenames.Vector;
   --
   -- The names of the shared libraries which the shared Library needs, as its dynamic section
   -- tells them (DT_NEEDED), for the loader to find ('libQt5Core.so.5' of libKF5FileMetaData.so),
   -- read from the file. None where it can not be read, as a script of the linker.


   function plain_Name (Symbol : in String) return String;
   --
   -- The name of the Symbol: that of C as it is ('deflate'), and that of C++ with its scopes as
   -- far as its mangling tells them plainly ('leveldb::DB::Open' of '_ZN7leveldb2DB4OpenERKNS_
   -- 7OptionsE...', 'leveldb::Slice::ToString' of '_ZNK7leveldb5Slice8ToStringB5cxx11Ev', and
   -- 'leveldb::DB' of its constructor '_ZN7leveldb2DBC2Ev'); else "", as of a vtable
   -- ('_ZTV...') or of a name in namespace std ('_ZNSt...'), which is no library's own.


end swig4ada_GUI.Exports;
