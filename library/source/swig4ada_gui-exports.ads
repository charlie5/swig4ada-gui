with
     swig4ada_GUI.Header;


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


   function plain_Name (Symbol : in String) return String;
   --
   -- The name of the Symbol: that of C as it is ('deflate'), and that of C++ with its scopes as
   -- far as its mangling tells them plainly ('leveldb::DB::Open' of '_ZN7leveldb2DB4OpenERKNS_
   -- 7OptionsE...', 'leveldb::Slice::ToString' of '_ZNK7leveldb5Slice8ToStringB5cxx11Ev', and
   -- 'leveldb::DB' of its constructor '_ZN7leveldb2DBC2Ev'); else "", as of a vtable
   -- ('_ZTV...') or of a name in namespace std ('_ZNSt...'), which is no library's own.


end swig4ada_GUI.Exports;
