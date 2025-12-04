public class Approvisionnement{
    public int Id{get;set;} 
    public string Reference{get;set;} 
    public System.DateTime DateApprov{get;set;}
    public int Quantite{get;set;}
    public decimal PrixTotal{get;set;}
    public int FournisseurId{get;set;}
    public int ArticleId{get;set;}
}
